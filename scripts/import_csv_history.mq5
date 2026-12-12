//+------------------------------------------------------------------+
//| import_csv_history.mq5                                            |
//| Builds a custom symbol from HistData M1 CSV files and forces every |
//| imported bar's spread to a fixed value, so the Strategy Tester's   |
//| generated ticks carry that spread and nothing else.                |
//| Config: MQL5/Files/histimport.cfg  (target, spread_points, dir)    |
//| Status: MQL5/Files/histimport_status.txt                           |
//+------------------------------------------------------------------+
string g_target = "XAUUSD_HD";
int    g_spread = 15;
string g_dir    = "hd";
int    g_status = INVALID_HANDLE;

void out(const string s)
{
   if(g_status != INVALID_HANDLE) { FileWrite(g_status, s); FileFlush(g_status); }
   Print("histimport: ", s);
}

void read_cfg()
{
   int h = FileOpen("histimport.cfg", FILE_READ | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE) return;
   while(!FileIsEnding(h))
   {
      string line = FileReadString(h);
      int eq = StringFind(line, "=");
      if(eq <= 0) continue;
      string k = StringSubstr(line, 0, eq), v = StringSubstr(line, eq + 1);
      StringTrimLeft(k); StringTrimRight(k); StringTrimLeft(v); StringTrimRight(v);
      if(k == "target")             g_target = v;
      else if(k == "spread_points") g_spread = (int)StringToInteger(v);
      else if(k == "dir")           g_dir = v;
   }
   FileClose(h);
}

void OnStart()
{
   read_cfg();
   g_status = FileOpen("histimport_status.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   out(StringFormat("start target=%s spread_points=%d dir=%s", g_target, g_spread, g_dir));

   SymbolSelect("XAUUSD", true);
   CustomSymbolDelete(g_target);
   if(!CustomSymbolCreate(g_target, "Custom\\HistData", "XAUUSD"))
   {
      out("CustomSymbolCreate failed, error " + IntegerToString(GetLastError()));
      FileClose(g_status);
      return;
   }
   CustomSymbolSetInteger(g_target, SYMBOL_SPREAD, g_spread);
   CustomSymbolSetInteger(g_target, SYMBOL_SPREAD_FLOAT, 0);
   CustomSymbolSetInteger(g_target, SYMBOL_TRADE_MODE, SYMBOL_TRADE_MODE_FULL);
   CustomSymbolSetInteger(g_target, SYMBOL_VISIBLE, 1);
   SymbolSelect(g_target, true);
   out(StringFormat("symbol %s ready, spec spread=%d points", g_target,
                    (int)SymbolInfoInteger(g_target, SYMBOL_SPREAD)));

   string files[];
   int nf = 0;
   string name;
   long fh = FileFindFirst(g_dir + "\\*.csv", name);
   if(fh == INVALID_HANDLE)
   {
      out("no csv files found in " + g_dir);
      FileClose(g_status);
      return;
   }
   do
   {
      ArrayResize(files, nf + 1);
      files[nf++] = name;
   } while(FileFindNext(fh, name));
   FileFindClose(fh);
   ArraySort(files);
   out("csv files: " + IntegerToString(nf));

   MqlRates buf[];
   ArrayResize(buf, 20000);
   int cnt = 0;
   long total = 0;
   datetime firstT = 0, lastT = 0;
   double pt = SymbolInfoDouble(g_target, SYMBOL_POINT);
   if(pt <= 0) pt = _Point;
   out(StringFormat("target point=%.5f", pt));
   for(int f = 0; f < nf; f++)
   {
      int h = FileOpen(g_dir + "\\" + files[f], FILE_READ | FILE_TXT | FILE_ANSI);
      if(h == INVALID_HANDLE)
      {
         out("cannot open " + files[f]);
         continue;
      }
      int inFile = 0;
      while(!FileIsEnding(h))
      {
         string line = FileReadString(h);
         if(StringLen(line) < 20) continue;
         string parts[];
         if(StringSplit(line, ';', parts) < 6) continue;
         string d = parts[0];
         string dt = StringSubstr(d, 0, 4) + "." + StringSubstr(d, 4, 2) + "." + StringSubstr(d, 6, 2) +
                     " " + StringSubstr(d, 9, 2) + ":" + StringSubstr(d, 11, 2);
         datetime tm = StringToTime(dt);
         if(tm <= 0) continue;
         buf[cnt].time        = tm;
         buf[cnt].open        = StringToDouble(parts[1]);
         buf[cnt].high        = StringToDouble(parts[2]);
         buf[cnt].low         = StringToDouble(parts[3]);
         buf[cnt].close       = StringToDouble(parts[4]);
         // HistData publishes no volume, and the tester decides how many ticks
         // to synthesise from tick_volume: 1 yields a single Close tick per bar
         // (the whole intrabar path is lost), 2 yields Open and Close only.
         // Use the bar's range in points as the tick count so the generated
         // path walks the real range in roughly one-point steps.
         int tv = (int)MathRound((buf[cnt].high - buf[cnt].low) / pt);
         if(tv < 4)    tv = 4;
         if(tv > 2000) tv = 2000;
         buf[cnt].tick_volume = tv;
         buf[cnt].real_volume = 0;
         buf[cnt].spread      = g_spread;
         cnt++; inFile++;
         if(cnt >= 20000)
         {
            if(CustomRatesUpdate(g_target, buf, cnt) < 0)
               out("CustomRatesUpdate failed, error " + IntegerToString(GetLastError()));
            if(firstT == 0) firstT = buf[0].time;
            lastT = buf[cnt - 1].time;
            total += cnt; cnt = 0;
         }
      }
      FileClose(h);
      out(StringFormat("%s bars=%d", files[f], inFile));
   }
   if(cnt > 0)
   {
      CustomRatesUpdate(g_target, buf, cnt);
      if(firstT == 0) firstT = buf[0].time;
      lastT = buf[cnt - 1].time;
      total += cnt;
   }
   out(StringFormat("total bars=%I64d", total));
   out("imported range: " + TimeToString(firstT) + " .. " + TimeToString(lastT));
   out("done");
   FileClose(g_status);
}
