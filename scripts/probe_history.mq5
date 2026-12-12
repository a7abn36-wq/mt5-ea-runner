//+------------------------------------------------------------------+
//| probe_history.mq5                                                 |
//| Asks the trade server how far back it will serve history for a    |
//| symbol: walks the years newest to oldest, then drills into the    |
//| earliest year that still answers, month by month.                 |
//| Writes MQL5/Files/history_probe.txt                               |
//+------------------------------------------------------------------+
string g_sym = "XAUUSD";
int    g_out = INVALID_HANDLE;

void out(const string s)
{
   if(g_out != INVALID_HANDLE) { FileWrite(g_out, s); FileFlush(g_out); }
   Print("probe: ", s);
}

void read_cfg()
{
   int h = FileOpen("probe.cfg", FILE_READ | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE) return;
   while(!FileIsEnding(h))
   {
      string line = FileReadString(h);
      int eq = StringFind(line, "=");
      if(eq <= 0) continue;
      string k = StringSubstr(line, 0, eq), v = StringSubstr(line, eq + 1);
      StringTrimLeft(k); StringTrimRight(k); StringTrimLeft(v); StringTrimRight(v);
      if(k == "symbol") g_sym = v;
   }
   FileClose(h);
}

int probe(ENUM_TIMEFRAMES tf, const datetime from, const datetime to)
{
   MqlRates r[];
   for(int a = 0; a < 3; a++)
   {
      int n = CopyRates(g_sym, tf, from, to, r);
      if(n > 0) return n;
      Sleep(5000);
   }
   return 0;
}

void scan(ENUM_TIMEFRAMES tf, const string name)
{
   out("=== " + name);
   int yearFirst = 0;
   for(int y = 2026; y >= 2005; y--)
   {
      datetime from = StringToTime(IntegerToString(y) + ".01.01");
      datetime to   = StringToTime(IntegerToString(y + 1) + ".01.01");
      int n = probe(tf, from, to);
      out(StringFormat("%s %d bars=%d", name, y, n));
      if(n > 0) yearFirst = y;
      else      break;
   }
   if(yearFirst == 0) { out(name + " EARLIEST=NONE"); return; }
   for(int m = 1; m <= 12; m++)
   {
      string ms = (m < 10 ? "0" : "") + IntegerToString(m);
      datetime from = StringToTime(IntegerToString(yearFirst) + "." + ms + ".01");
      datetime to   = (datetime)(from + 31 * 86400);
      int n = probe(tf, from, to);
      out(StringFormat("%s %d.%s bars=%d", name, yearFirst, ms, n));
      if(n > 0)
      {
         out(StringFormat("%s EARLIEST=%d.%s", name, yearFirst, ms));
         return;
      }
   }
   out(name + " EARLIEST=unknown");
}

void OnStart()
{
   read_cfg();
   g_out = FileOpen("history_probe.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   out("symbol=" + g_sym);
   SymbolSelect(g_sym, true);
   scan(PERIOD_M1,  "M1");
   scan(PERIOD_M5,  "M5");
   scan(PERIOD_M15, "M15");
   scan(PERIOD_H1,  "H1");
   out("done");
   FileClose(g_out);
}
