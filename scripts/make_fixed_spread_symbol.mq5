//+------------------------------------------------------------------+
//| make_fixed_spread_symbol.mq5                                      |
//| Builds a custom symbol cloned from a real broker symbol with a    |
//| FIXED spread, and imports that symbol's M1 bars so the Strategy   |
//| Tester can generate ticks with the fixed spread applied.          |
//|                                                                   |
//| Config: MQL5/Files/fixspread.cfg                                  |
//|   source=XAUUSD                                                   |
//|   target=XAUUSD_FIX                                               |
//|   spread_price=0.15      (price units, converted to points)       |
//|   measure=1              (also sample the source feed's spread)   |
//| Status: MQL5/Files/fixspread_status.txt                           |
//+------------------------------------------------------------------+
string g_src = "XAUUSD";
string g_dst = "XAUUSD_FIX";
double g_spread_price = 0.15;
int    g_measure = 1;
datetime g_from = D'2025.12.09';
datetime g_to   = D'2026.12.08';
int    g_status = INVALID_HANDLE;

void out(const string line)
{
   if(g_status != INVALID_HANDLE)
   {
      FileWrite(g_status, line);
      FileFlush(g_status);
   }
   Print("fixspread: ", line);
}

void read_cfg()
{
   int h = FileOpen("fixspread.cfg", FILE_READ | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE)
   {
      Print("fixspread: no cfg file, using defaults");
      return;
   }
   while(!FileIsEnding(h))
   {
      string line = FileReadString(h);
      int eq = StringFind(line, "=");
      if(eq <= 0) continue;
      string k = StringSubstr(line, 0, eq);
      string v = StringSubstr(line, eq + 1);
      StringTrimLeft(k); StringTrimRight(k);
      StringTrimLeft(v); StringTrimRight(v);
      if(k == "source")            g_src = v;
      else if(k == "target")       g_dst = v;
      else if(k == "spread_price") g_spread_price = StringToDouble(v);
      else if(k == "measure")      g_measure = (int)StringToInteger(v);
      else if(k == "from")         g_from = StringToTime(v);
      else if(k == "to")           g_to   = StringToTime(v);
   }
   FileClose(h);
}

// average / min / max spread of the source feed in points, sampled from ticks
void measure_spread(const datetime from, const datetime to, const double point)
{
   MqlTick ticks[];
   int windows = 12;
   long total = 0;
   double sum = 0.0, mn = 1e12, mx = 0.0;
   long span = (long)(to - from);
   for(int w = 0; w < windows; w++)
   {
      datetime t0 = (datetime)(from + (span * w) / windows);
      int got = 0;
      for(int attempt = 0; attempt < 6 && got <= 0; attempt++)
      {
         got = CopyTicks(g_src, ticks, COPY_TICKS_ALL, (ulong)t0 * 1000, 20000);
         if(got <= 0) Sleep(5000);
      }
      if(got <= 0) continue;
      for(int i = 0; i < got; i++)
      {
         if(ticks[i].ask > 0 && ticks[i].bid > 0 && ticks[i].ask >= ticks[i].bid)
         {
            double sp = (ticks[i].ask - ticks[i].bid) / point;
            sum += sp;
            if(sp < mn) mn = sp;
            if(sp > mx) mx = sp;
            total++;
         }
      }
   }
   if(total > 0)
   {
      out(StringFormat("feed_spread_points_avg=%.1f", sum / (double)total));
      out(StringFormat("feed_spread_points_min=%.1f", mn));
      out(StringFormat("feed_spread_points_max=%.1f", mx));
      out(StringFormat("feed_spread_samples=%I64d", total));
   }
   else
      out("feed_spread=none (tick history not available in the terminal)");
}

void OnStart()
{
   read_cfg();
   g_status = FileOpen("fixspread_status.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   out("start source=" + g_src + " target=" + g_dst + " spread_price=" + DoubleToString(g_spread_price, 4));

   if(!SymbolSelect(g_src, true))
   {
      out("cannot select source symbol, error " + IntegerToString(GetLastError()));
      FileClose(g_status);
      return;
   }
   double point  = SymbolInfoDouble(g_src, SYMBOL_POINT);
   int    digits = (int)SymbolInfoInteger(g_src, SYMBOL_DIGITS);
   if(point <= 0)
   {
      out("source point is zero");
      FileClose(g_status);
      return;
   }
   int spread_points = (int)MathRound(g_spread_price / point);
   out(StringFormat("source digits=%d point=%.5f -> spread_points=%d (= %.3f price)",
                    digits, point, spread_points, spread_points * point));

   // rebuild the custom symbol from scratch
   CustomSymbolDelete(g_dst);
   if(!CustomSymbolCreate(g_dst, "Custom\\FixedSpread", g_src))
   {
      out("CustomSymbolCreate failed, error " + IntegerToString(GetLastError()));
      FileClose(g_status);
      return;
   }
   CustomSymbolSetInteger(g_dst, SYMBOL_SPREAD, spread_points);
   CustomSymbolSetInteger(g_dst, SYMBOL_SPREAD_FLOAT, 0);
   CustomSymbolSetInteger(g_dst, SYMBOL_TRADE_MODE, SYMBOL_TRADE_MODE_FULL);
   CustomSymbolSetInteger(g_dst, SYMBOL_VISIBLE, 1);
   SymbolSelect(g_dst, true);
   out(StringFormat("custom symbol %s created, spread now %d points (fixed=%d)",
                    g_dst, (int)SymbolInfoInteger(g_dst, SYMBOL_SPREAD),
                    (int)SymbolInfoInteger(g_dst, SYMBOL_SPREAD_FLOAT)));

   // pull the source M1 history for the whole window, one month at a time,
   // then copy each slice into the custom symbol. CopyRates with a date range
   // makes the terminal ask the server for that history first.
   // The terminal downloads history on demand, and how deep it has got varies
   // between runs. Wait until the M1 series really starts at the window start
   // before copying anything, otherwise a partial year slips through.
   datetime earliest = 0;
   for(int i = 0; i < 60; i++)
   {
      earliest = (datetime)SeriesInfoInteger(g_src, PERIOD_M1, SERIES_FIRSTDATE);
      if(earliest > 0 && earliest <= g_from + 3 * 86400) break;
      MqlRates probe[];
      CopyRates(g_src, PERIOD_M1, g_from, g_from + 7 * 86400, probe);
      Sleep(5000);
   }
   out("source M1 series starts " + TimeToString(earliest));
   if(earliest == 0 || earliest > g_from + 7 * 86400)
   {
      out("source M1 history does not reach the window start; aborting");
      FileClose(g_status);
      return;
   }

   out(StringFormat("importing M1 %s .. %s", TimeToString(g_from), TimeToString(g_to)));
   MqlRates rates[];
   long added = 0;
   int  months = 0;
   datetime firstRate = 0, lastRate = 0;
   datetime cur = g_from;
   while(cur < g_to)
   {
      datetime next = (datetime)(cur + 30 * 24 * 3600);
      if(next > g_to) next = g_to;
      int n = 0;
      for(int attempt = 0; attempt < 6 && n <= 0; attempt++)
      {
         n = CopyRates(g_src, PERIOD_M1, cur, next, rates);
         if(n <= 0) Sleep(5000);
      }
      if(n > 0)
      {
         // MqlRates carries the bar's own spread, and the tester generates
         // ticks with that value. Overwrite it so the fixed spread is the one
         // that actually gets tested.
         for(int i = 0; i < n; i++) rates[i].spread = spread_points;
         if(CustomRatesUpdate(g_dst, rates, n) < 0)
         {
            out("CustomRatesUpdate failed at " + TimeToString(cur) + " error " + IntegerToString(GetLastError()));
            break;
         }
         added += n;
         months++;
         if(firstRate == 0 || rates[0].time < firstRate)  firstRate = rates[0].time;
         if(rates[n - 1].time > lastRate)                 lastRate = rates[n - 1].time;
      }
      else
         out("no M1 bars returned for " + TimeToString(cur) + " .. " + TimeToString(next));
      cur = next;
   }
   out(StringFormat("rates copied: %I64d over %d monthly slices", added, months));
   out("imported range: " + TimeToString(firstRate) + " .. " + TimeToString(lastRate));

   int now = Bars(g_dst, PERIOD_M1);
   if(now <= 0)
   {
      // force the series to load
      MqlRates probe[];
      CopyRates(g_dst, PERIOD_M1, 0, 1, probe);
      now = Bars(g_dst, PERIOD_M1);
   }
   out("custom symbol M1 bars: " + IntegerToString(now));
   datetime first_bar = (datetime)SeriesInfoInteger(g_dst, PERIOD_M1, SERIES_FIRSTDATE);
   datetime last_bar  = (datetime)SeriesInfoInteger(g_dst, PERIOD_M1, SERIES_LASTBAR_DATE);
   out("custom symbol range: " + TimeToString(first_bar) + " .. " + TimeToString(last_bar));

   if(g_measure != 0)
   {
      out("measuring the source feed spread over the tester window");
      measure_spread(g_from, g_to, point);
   }
   out("done");
   FileClose(g_status);
}
