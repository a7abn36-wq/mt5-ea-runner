#!/usr/bin/env python3
"""Turn a run's deals into a per-trade file, and record the run.

Usage: python export_trades.py <deals_csv> <tag> [report_json]

Reads deals_<tag>.csv (written by parse_report.py from the tester report) and
writes:
  trades_<tag>.csv   one row per closed trade: entry and exit time, price,
                     volume, gross profit, commission, swap, net profit
  run_<tag>.json     the run record: configuration, counts, sums, and the
                     reconciliation against the report's Total Net Profit
  runs/index.jsonl   one line per run, appended (the permanent trial register)

Entry and exit are paired FIFO within each side, which is exact on a netting
account and the standard reconstruction on a hedging one. The deals file stays
the raw ground truth; nothing here is estimated.
"""
import csv
import hashlib
import json
import os
import sys
from collections import deque
from datetime import datetime, timezone

TRADE_FIELDS = [
    'trade', 'side', 'volume', 'entry_time', 'entry_price', 'exit_time',
    'exit_price', 'gross_profit', 'commission', 'swap', 'net_profit',
    'duration_minutes', 'entry_deal', 'exit_deal', 'comment',
]


def fnum(x):
    try:
        return float(x)
    except (TypeError, ValueError):
        return 0.0


def parse_time(s):
    for fmt in ('%Y.%m.%d %H:%M:%S', '%Y.%m.%d %H:%M'):
        try:
            return datetime.strptime(s.strip(), fmt)
        except (ValueError, AttributeError):
            continue
    return None


def sha256(path):
    h = hashlib.sha256()
    with open(path, 'rb') as f:
        for chunk in iter(lambda: f.read(65536), b''):
            h.update(chunk)
    return h.hexdigest()


def main():
    if len(sys.argv) < 3:
        print('usage: export_trades.py <deals_csv> <tag> [report_json]')
        return 2
    deals_path, tag = sys.argv[1], sys.argv[2]
    report_path = sys.argv[3] if len(sys.argv) > 3 else 'report_%s.json' % tag

    with open(deals_path, newline='', encoding='utf-8') as f:
        deals = list(csv.DictReader(f))

    report = {}
    if os.path.exists(report_path):
        try:
            report = json.load(open(report_path, encoding='utf-8'))
        except (OSError, ValueError):
            report = {}

    # open lots per side, oldest first
    open_lots = {'buy': deque(), 'sell': deque()}
    trades = []

    for d in deals:
        direction = (d.get('direction') or '').strip()
        kind = (d.get('type') or '').strip().lower()
        if direction not in ('in', 'out', 'inout') or kind not in ('buy', 'sell'):
            continue  # balance rows and anything that is not a trade
        volume = fnum(d.get('volume'))
        if volume <= 0:
            continue
        price = fnum(d.get('price'))
        when = parse_time(d.get('time') or '')
        commission = fnum(d.get('commission'))
        swap = fnum(d.get('swap'))
        profit = fnum(d.get('profit'))

        if direction == 'in':
            open_lots[kind].append({
                'time': when, 'time_raw': d.get('time'), 'price': price,
                'volume': volume, 'remaining': volume, 'commission': commission,
                'swap': swap, 'deal': d.get('deal'), 'comment': d.get('comment') or '',
            })
            continue

        # 'out' closes the opposite side; 'inout' closes then reopens on this side
        closing_side = 'sell' if kind == 'buy' else 'buy'
        left = volume
        while left > 1e-9 and open_lots[closing_side]:
            lot = open_lots[closing_side][0]
            take = min(left, lot['remaining'])
            share = take / volume if volume else 0.0
            lot_share = take / lot['volume'] if lot['volume'] else 0.0
            gross = profit * share
            comm = commission * share + lot['commission'] * lot_share
            sw = swap * share + lot['swap'] * lot_share
            dur = None
            if lot['time'] and when:
                dur = round((when - lot['time']).total_seconds() / 60.0, 1)
            trades.append({
                'trade': len(trades) + 1,
                'side': closing_side,
                'volume': round(take, 2),
                'entry_time': lot['time_raw'],
                'entry_price': lot['price'],
                'exit_time': d.get('time'),
                'exit_price': price,
                'gross_profit': round(gross, 2),
                'commission': round(comm, 2),
                'swap': round(sw, 2),
                'net_profit': round(gross + comm + sw, 2),
                'duration_minutes': dur,
                'entry_deal': lot['deal'],
                'exit_deal': d.get('deal'),
                'comment': d.get('comment') or '',
            })
            lot['remaining'] -= take
            left -= take
            if lot['remaining'] <= 1e-9:
                open_lots[closing_side].popleft()

        if direction == 'inout' and left > 1e-9:
            open_lots[kind].append({
                'time': when, 'time_raw': d.get('time'), 'price': price,
                'volume': left, 'remaining': left, 'commission': 0.0,
                'swap': 0.0, 'deal': d.get('deal'), 'comment': d.get('comment') or '',
            })

    with open('trades_%s.csv' % tag, 'w', newline='', encoding='utf-8') as f:
        w = csv.DictWriter(f, fieldnames=TRADE_FIELDS)
        w.writeheader()
        for t in trades:
            w.writerow(t)

    summary = report.get('summary', {})
    report_net = summary.get('total_net_profit')
    report_trades = summary.get('total_trades')
    net = round(sum(t['net_profit'] for t in trades), 2)
    wins = sum(1 for t in trades if t['net_profit'] > 0)
    losses = sum(1 for t in trades if t['net_profit'] < 0)
    delta = None if report_net is None else round(net - float(report_net), 2)

    run = {
        'tag': tag,
        'run_id': os.environ.get('GITHUB_RUN_ID'),
        'repo': os.environ.get('GITHUB_REPOSITORY'),
        'written_at': datetime.now(timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
        'config': {
            'symbol': summary.get('symbol'),
            'period': summary.get('period'),
            'model': summary.get('model'),
            'from': summary.get('from'),
            'to': summary.get('to'),
            'deposit': summary.get('initial_deposit'),
            'currency': summary.get('currency'),
            'expert': summary.get('expert'),
            'spread': summary.get('spread'),
            'history_quality': summary.get('history_quality'),
            'ini': summary.get('ini'),
        },
        'counts': {
            'deals': len(deals),
            'trades': len(trades),
            'wins': wins,
            'losses': losses,
            'report_total_trades': report_trades,
            'open_lots_at_end': sum(len(q) for q in open_lots.values()),
        },
        'pnl': {
            'net_from_trades': net,
            'net_from_report': report_net,
            'difference': delta,
            'gross_profit': round(sum(t['gross_profit'] for t in trades), 2),
            'commission': round(sum(t['commission'] for t in trades), 2),
            'swap': round(sum(t['swap'] for t in trades), 2),
        },
        'files': {
            'deals_csv': {'name': os.path.basename(deals_path), 'sha256': sha256(deals_path)},
            'trades_csv': {'name': 'trades_%s.csv' % tag, 'sha256': sha256('trades_%s.csv' % tag)},
        },
    }
    json.dump(run, open('run_%s.json' % tag, 'w', encoding='utf-8'), indent=2, ensure_ascii=False)

    os.makedirs('runs', exist_ok=True)
    line = {
        'tag': tag,
        'run_id': run['run_id'],
        'at': run['written_at'],
        'symbol': summary.get('symbol'),
        'period': summary.get('period'),
        'from': summary.get('from'),
        'to': summary.get('to'),
        'trades': len(trades),
        'net': net,
        'trades_sha256': run['files']['trades_csv']['sha256'],
    }
    with open(os.path.join('runs', 'index.jsonl'), 'a', encoding='utf-8') as f:
        f.write(json.dumps(line, ensure_ascii=False) + '\n')

    print('deals read: %d' % len(deals))
    print('trades written: %d (wins %d, losses %d)' % (len(trades), wins, losses))
    print('net from trades: %s | net from report: %s | difference: %s' % (net, report_net, delta))
    print('open lots left at the end: %d' % run['counts']['open_lots_at_end'])

    if report_trades and not trades:
        print('LOGGING-GAP the report counts %s trades but no closed trade could be paired from the deals file' % report_trades)
        return 2
    if delta is not None and abs(delta) > 0.05:
        print('LOGGING-GAP trades net %s does not match the report net %s' % (net, report_net))
        return 3
    return 0


if __name__ == '__main__':
    sys.exit(main())
