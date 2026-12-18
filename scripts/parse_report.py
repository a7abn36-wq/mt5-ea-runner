#!/usr/bin/env python3
"""Parse an MT5 Strategy Tester HTML report into numbers.

Usage: python parse_report.py <report.htm> <tag>
Writes report_<tag>.json, deals_<tag>.csv, equity_<tag>.png
Everything printed here is what the tester produced; no estimates.
"""
import re, html, json, sys, csv, os, glob
try:
    sys.stdout.reconfigure(encoding='utf-8', errors='replace')
except Exception:
    pass
from collections import defaultdict

path, tag = sys.argv[1], sys.argv[2]
raw = open(path, 'rb').read()
try:
    s = raw.decode('utf-16')
except UnicodeError:
    s = raw.decode('utf-8', errors='replace')


def cells(row):
    out = []
    for c in re.findall(r'<t[dh][^>]*>(.*?)</t[dh]>', row, re.S):
        t = re.sub(r'<[^>]+>', '', c)
        t = html.unescape(t).replace('\xa0', ' ')
        out.append(' '.join(t.split()))
    return out


def num(x):
    if x is None:
        return None
    x = x.replace(' ', '').replace('\xa0', '').replace(',', '')
    m = re.match(r'^-?\d+(?:\.\d+)?', x)
    return float(m.group(0)) if m else None


def pct(x):
    if x is None:
        return None
    m = re.search(r'\((-?\d+(?:\.\d+)?)%\)', x)
    if m:
        return float(m.group(1))
    m = re.match(r'^(-?\d+(?:\.\d+)?)%', x)
    return float(m.group(1)) if m else None


rows = re.findall(r'<tr[^>]*>(.*?)</tr>', s, re.S)

settings, results = {}, {}
deal_rows = []
in_deals = False
for r in rows:
    c = cells(r)
    if not c:
        continue
    if len(c) == 13 and c[0] == 'Time' and 'Deal' in c and 'Direction' in c:
        in_deals = True
        continue
    if in_deals:
        if re.match(r'^\d{4}\.\d{2}\.\d{2}', c[0] if c else ''):
            deal_rows.append(c)
        continue
    for i in range(len(c) - 1):
        if c[i].endswith(':') and len(c[i]) < 45:
            results.setdefault(c[i][:-1], c[i + 1])

# settings block sits above Results; rebuild settings from the first table only
head = s[:s.find('>Results<')] if '>Results<' in s else s
settings = {}
for r in re.findall(r'<tr[^>]*>(.*?)</tr>', head, re.S):
    c = cells(r)
    for i in range(len(c) - 1):
        if c[i].endswith(':') and len(c[i]) < 45:
            settings.setdefault(c[i][:-1], c[i + 1])

out = {
    'tag': tag,
    'settings': settings,
    'results_raw': results,
}

# --- headline numbers -------------------------------------------------------
def g(key):
    return results.get(key)

sg = lambda k: settings.get(k) if settings.get(k) is not None else results.get(k)
ini = {}
if os.path.exists('tester_%s.ini' % tag):
    sec = None
    for line in open('tester_%s.ini' % tag, errors='replace'):
        line = line.strip()
        if line.startswith('['):
            sec = line
            continue
        if '=' in line and sec == '[Tester]':
            k, v = line.split('=', 1)
            ini[k] = v

summary = {
    'history_quality': sg('History Quality'),
    'bars': num(sg('Bars')),
    'ticks': num(sg('Ticks')),
    'expert': sg('Expert'),
    'symbol': sg('Symbol'),
    'period': sg('Period'),
    'model': ini.get('Model'),
    'from': ini.get('FromDate'),
    'to': ini.get('ToDate'),
    'spread': sg('Spread'),
    'initial_deposit': num(sg('Initial Deposit')),
    'leverage': sg('Leverage'),
    'currency': sg('Currency'),
    'total_net_profit': num(g('Total Net Profit')),
    'gross_profit': num(g('Gross Profit')),
    'gross_loss': num(g('Gross Loss')),
    'profit_factor': num(g('Profit Factor')),
    'expected_payoff': num(g('Expected Payoff')),
    'recovery_factor': num(g('Recovery Factor')),
    'sharpe': num(g('Sharpe Ratio')),
    'total_trades': num(g('Total Trades')),
    'balance_dd_abs': num(g('Balance Drawdown Absolute')),
    'balance_dd_max': num(g('Balance Drawdown Maximal')),
    'balance_dd_max_pct': pct(g('Balance Drawdown Maximal')),
    'equity_dd_abs': num(g('Equity Drawdown Absolute')),
    'equity_dd_max': num(g('Equity Drawdown Maximal')),
    'equity_dd_max_pct': pct(g('Equity Drawdown Maximal')),
    'margin_level': g('Margin Level'),
    'long_trades': g('Long Trades (won %)'),
    'short_trades': g('Short Trades (won %)'),
    'profit_trades': g('Profit Trades (% of total)'),
    'loss_trades': g('Loss Trades (% of total)'),
    'largest_profit_trade': g('Largest profit trade'),
    'largest_loss_trade': g('Largest loss trade'),
    'max_consecutive_wins': g('Maximum consecutive wins ($)'),
    'max_consecutive_losses': g('Maximum consecutive losses ($)'),
    'final_balance': num(g('Balance')),
    'ini': ini,
}
out['summary'] = summary

# --- deals ------------------------------------------------------------------
deals = []
for c in deal_rows:
    if len(c) < 13:
        continue
    d = {
        'time': c[0], 'deal': c[1], 'symbol': c[2], 'type': c[3], 'direction': c[4],
        'volume': num(c[5]), 'price': num(c[6]), 'order': c[7],
        'commission': num(c[8]), 'swap': num(c[9]), 'profit': num(c[10]),
        'balance': num(c[11]), 'comment': c[12],
    }
    deals.append(d)

DEAL_FIELDS = ['time', 'deal', 'symbol', 'type', 'direction', 'volume', 'price',
               'order', 'commission', 'swap', 'profit', 'balance', 'comment']
with open(f'deals_{tag}.csv', 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=DEAL_FIELDS)
    w.writeheader()
    for d in deals:
        w.writerow(d)
print('deals written: %d' % len(deals))
if not deals:
    print('DEALS-EMPTY the report held no deals table rows')

# --- basket reconstruction from deals --------------------------------------
# 'in' deal: type is the position side opened.  'out' deal: type is the closing
# side, so the position closed is the opposite side.
open_cnt = {'buy': 0, 'sell': 0}
open_vol = {'buy': 0.0, 'sell': 0.0}
peak = {'buy': (0, 0.0, None), 'sell': (0, 0.0, None), 'total': (0, 0.0, None)}
pnl_side = defaultdict(float)
closed_side = defaultdict(int)
wins_side = defaultdict(int)
year_pnl = defaultdict(float)
year_closed = defaultdict(int)
year_dd = {}
bal_peak = None
max_bal_dd = 0.0
curve = []
closed_profits = []

for d in deals:
    t = d['type']
    if d['direction'] == 'in' and t in open_cnt:
        open_cnt[t] += 1
        open_vol[t] += d['volume'] or 0
        if open_cnt[t] > peak[t][0]:
            peak[t] = (open_cnt[t], open_vol[t], d['time'])
        tot_cnt = open_cnt['buy'] + open_cnt['sell']
        tot_vol = open_vol['buy'] + open_vol['sell']
        if tot_cnt > peak['total'][0]:
            peak['total'] = (tot_cnt, tot_vol, d['time'])
    elif d['direction'] in ('out', 'inout') and t in open_cnt:
        side = 'sell' if t == 'buy' else 'buy'
        open_cnt[side] = max(0, open_cnt[side] - 1)
        open_vol[side] = max(0.0, open_vol[side] - (d['volume'] or 0))
        p = d['profit'] or 0.0
        pnl_side[side] += p
        closed_side[side] += 1
        if p > 0:
            wins_side[side] += 1
        y = d['time'][:4]
        year_pnl[y] += p
        year_closed[y] += 1
        closed_profits.append(p)
    if d['balance'] is not None:
        curve.append((d['time'], d['balance']))
        if bal_peak is None or d['balance'] > bal_peak:
            bal_peak = d['balance']
        dd = bal_peak - d['balance']
        max_bal_dd = max(max_bal_dd, dd)
        y = d['time'][:4]
        year_dd[y] = max(year_dd.get(y, 0.0), dd)

out['baskets'] = {
    'max_positions_per_side': {k: peak[k][0] for k in ('buy', 'sell')},
    'max_lots_per_side': {k: round(peak[k][1], 2) for k in ('buy', 'sell')},
    'max_positions_both_sides': peak['total'][0],
    'max_lots_both_sides': round(peak['total'][1], 2),
    'peak_time': {k: peak[k][2] for k in ('buy', 'sell', 'total')},
}
out['by_side'] = {
    k: {'closed': closed_side[k], 'wins': wins_side[k],
        'pnl': round(pnl_side[k], 2),
        'win_rate_pct': round(100.0 * wins_side[k] / closed_side[k], 1) if closed_side[k] else None}
    for k in ('buy', 'sell')
}
out['by_year'] = {
    y: {'pnl': round(year_pnl[y], 2), 'closed': year_closed[y],
        'max_balance_dd': round(year_dd.get(y, 0.0), 2)}
    for y in sorted(set(list(year_pnl) + list(year_closed)))
}
out['deal_count'] = len(deals)
out['max_balance_dd_from_deals'] = round(max_bal_dd, 2)

# --- stop-out / margin call check in the tester log -------------------------
log_hits = []
for f in glob.glob('tester_*.log') + glob.glob('*.log'):
    try:
        txt = open(f, 'r', errors='replace').read()
    except OSError:
        continue
    for line in txt.splitlines():
        low = line.lower()
        if 'stop out' in low or 'margin call' in low or 'not enough money' in low or 'no money' in low:
            log_hits.append(line.strip()[:300])
out['stopout_log_hits'] = log_hits[:40]

json.dump(out, open(f'report_{tag}.json', 'w', encoding='utf-8'), indent=2, ensure_ascii=False)
print(json.dumps(out['summary'], indent=2, ensure_ascii=False))
print(json.dumps(out['baskets'], indent=2))
print(json.dumps(out['by_side'], indent=2))
print(json.dumps(out['by_year'], indent=2))
print('stopout hits:', len(log_hits))

# --- equity curve -----------------------------------------------------------
try:
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    from datetime import datetime
    if curve:
        xs = [datetime.strptime(c[0], '%Y.%m.%d %H:%M:%S') for c in curve]
        ys = [c[1] for c in curve]
        plt.figure(figsize=(14, 6))
        plt.plot(xs, ys, lw=0.9)
        plt.title(f'Volt Grid EA - closed balance, {tag}')
        plt.grid(alpha=.3)
        plt.tight_layout()
        plt.savefig(f'equity_{tag}.png', dpi=110)
        print('wrote equity_%s.png' % tag)
except Exception as e:
    print('equity plot skipped:', e)
