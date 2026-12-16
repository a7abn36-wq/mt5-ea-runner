//+------------------------------------------------------------------+
//| chart_setup_ea: one clean XAUUSD chart, cosmetics, then apply a   |
//| template that carries the Wolf EA so the EA itself draws the      |
//| indicator's visuals. Reads MQL5\Files\chart.cfg.                  |
//+------------------------------------------------------------------+
input string InpCfg = "chart.cfg";

void Log(string s)
  {
   Print(s);
   int h = FileOpen("chart_status.txt", FILE_READ | FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE) h = FileOpen("chart_status.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(h != INVALID_HANDLE) { FileSeek(h, 0, SEEK_END); FileWrite(h, s); FileClose(h); }
  }

void OnStart()
  {
   string sym = "XAUUSD";
   ENUM_TIMEFRAMES per = PERIOD_M15;
   int pal = 0;
   int hc = FileOpen(InpCfg, FILE_READ | FILE_TXT | FILE_ANSI);
   if(hc != INVALID_HANDLE)
     {
      while(!FileIsEnding(hc))
        {
         string ln = FileReadString(hc);
         if(StringFind(ln, "symbol=") == 0) sym = StringSubstr(ln, 7);
         if(StringFind(ln, "palette=") == 0) pal = (int)StringToInteger(StringSubstr(ln, 8));
         if(StringFind(ln, "period=") == 0)
           {
            string p = StringSubstr(ln, 7);
            if(p == "M5")  per = PERIOD_M5;
            if(p == "M15") per = PERIOD_M15;
            if(p == "M30") per = PERIOD_M30;
            if(p == "H1")  per = PERIOD_H1;
            if(p == "H4")  per = PERIOD_H4;
           }
        }
      FileClose(hc);
     }
   FileDelete("chart_status.txt");
   int hpal = FileOpen("wstf_palette.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(hpal != INVALID_HANDLE) { FileWrite(hpal, IntegerToString(pal)); FileClose(hpal); }
   Log("start " + sym + " " + EnumToString(per) + " palette=" + IntegerToString(pal));

   color bg = C'15,14,23', cand = C'45,45,65';
   if(pal == 1) { bg = C'14,17,22';  cand = C'40,50,62'; }
   if(pal == 2) { bg = C'7,8,12';    cand = C'40,45,60'; }
   if(pal == 3) { bg = C'18,16,14';  cand = C'56,48,40'; }

   if(!SymbolSelect(sym, true)) Log("SymbolSelect failed " + IntegerToString(GetLastError()));
   int w0 = 0;
   while(SymbolInfoDouble(sym, SYMBOL_BID) <= 0 && w0 < 120) { Sleep(1000); w0++; }
   Log("symbol ready bid=" + DoubleToString(SymbolInfoDouble(sym, SYMBOL_BID), 2) + " after " + IntegerToString(w0) + "s");

   long cid = ChartFirst();
   while(cid >= 0)
     {
      long nxt = ChartNext(cid);
      if(ChartSymbol(cid) != sym || ChartPeriod(cid) != per) ChartClose(cid);
      cid = nxt;
     }
   long ch = ChartOpen(sym, per);
   if(ch == 0)
     {
      Log("ChartOpen failed " + IntegerToString(GetLastError()) + " - falling back to the current chart");
      ChartSetSymbolPeriod(0, sym, per);
      ch = ChartFirst();
     }
   if(ch == 0) { Log("no chart available"); return; }
   ChartSetInteger(ch, CHART_BRING_TO_TOP, true);
   Log("chart opened id=" + IntegerToString(ch));

   int w = 0;
   while(Bars(sym, per) < 300 && w < 180) { Sleep(1000); w++; }
   Log("bars " + IntegerToString(Bars(sym, per)) + " after " + IntegerToString(w) + "s");

   ChartSetInteger(ch, CHART_MODE, CHART_CANDLES);
   ChartSetInteger(ch, CHART_COLOR_BACKGROUND, bg);
   ChartSetInteger(ch, CHART_COLOR_FOREGROUND, clrWhite);
   ChartSetInteger(ch, CHART_COLOR_GRID, C'35,35,55');
   ChartSetInteger(ch, CHART_SHOW_GRID, false);
   ChartSetInteger(ch, CHART_COLOR_CHART_UP, clrWhite);
   ChartSetInteger(ch, CHART_COLOR_CHART_DOWN, clrWhite);
   ChartSetInteger(ch, CHART_COLOR_CANDLE_BULL, clrBlack);
   ChartSetInteger(ch, CHART_COLOR_CANDLE_BEAR, clrWhite);
   ChartSetInteger(ch, CHART_SHOW_OHLC, false);
   ChartSetInteger(ch, CHART_SHOW_PERIOD_SEP, false);
   ChartSetInteger(ch, CHART_SHOW_TRADE_LEVELS, false);
   ChartSetInteger(ch, CHART_SHOW_VOLUMES, CHART_VOLUME_HIDE);
   ChartSetInteger(ch, CHART_SHOW_ONE_CLICK, false);

   // the template carries the expert, so applying it attaches the EA to this
   // chart and its OnInit draws the indicator's visuals itself
   bool tpl = ChartApplyTemplate(ch, "wolf_ea.tpl");
   Log("ChartApplyTemplate=" + (tpl ? "true" : "false") + " err=" + IntegerToString(GetLastError()));
   Sleep(6000);

   // re-apply the cosmetics the template may have reset
   ChartSetInteger(ch, CHART_MODE, CHART_CANDLES);
   ChartSetInteger(ch, CHART_COLOR_BACKGROUND, bg);
   ChartSetInteger(ch, CHART_COLOR_FOREGROUND, clrWhite);
   ChartSetInteger(ch, CHART_SHOW_GRID, false);
   ChartSetInteger(ch, CHART_COLOR_CHART_UP, clrWhite);
   ChartSetInteger(ch, CHART_COLOR_CHART_DOWN, clrWhite);
   ChartSetInteger(ch, CHART_COLOR_CANDLE_BULL, clrBlack);
   ChartSetInteger(ch, CHART_COLOR_CANDLE_BEAR, clrWhite);
   ChartSetInteger(ch, CHART_SHOW_OHLC, false);
   ChartSetInteger(ch, CHART_SHOW_TRADE_LEVELS, false);
   ChartSetInteger(ch, CHART_SHOW_VOLUMES, CHART_VOLUME_HIDE);
   ChartSetInteger(ch, CHART_SHOW_ONE_CLICK, false);
   Log("objects on chart=" + IntegerToString(ObjectsTotal(ch, -1)));

   ChartSetInteger(ch, CHART_SCALE, 0);
   ChartNavigate(ch, CHART_END, 0);
   ChartRedraw(ch);
   Log("ready wide");
   for(int i = 0; i < 9; i++) { Sleep(5000); ChartRedraw(ch); }

   ChartSetInteger(ch, CHART_SCALE, 3);
   ChartNavigate(ch, CHART_END, -18);
   ChartRedraw(ch);
   Log("ready zoom");
   for(int i = 0; i < 150; i++) { Sleep(5000); ChartRedraw(ch); }
  }
