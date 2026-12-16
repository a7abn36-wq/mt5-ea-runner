//+------------------------------------------------------------------+
//| chart_setup: put the symbol on one clean chart, apply the Wolf    |
//| SuperTrend Fusion indicator and keep it alive for the screenshot. |
//| Reads MQL5\Files\chart.cfg  (symbol=..., period=...)              |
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

   // the symbol must be selected in Market Watch before a chart can open on it
   if(!SymbolSelect(sym, true)) Log("SymbolSelect failed " + IntegerToString(GetLastError()));
   int w0 = 0;
   while(SymbolInfoDouble(sym, SYMBOL_BID) <= 0 && w0 < 120) { Sleep(1000); w0++; }
   Log("symbol ready bid=" + DoubleToString(SymbolInfoDouble(sym, SYMBOL_BID), 2) + " after " + IntegerToString(w0) + "s");

   // one clean chart: close everything, open a single new one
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
   // neutral MT5 dark scheme: hollow white up candles, filled white down
   ChartSetInteger(ch, CHART_COLOR_CHART_UP, clrWhite);
   ChartSetInteger(ch, CHART_COLOR_CHART_DOWN, clrWhite);
   ChartSetInteger(ch, CHART_COLOR_CANDLE_BULL, clrBlack);
   ChartSetInteger(ch, CHART_COLOR_CANDLE_BEAR, clrWhite);
   ChartSetInteger(ch, CHART_SHOW_OHLC, false);
   ChartSetInteger(ch, CHART_SHOW_PERIOD_SEP, false);
   ChartSetInteger(ch, CHART_SHOW_TRADE_LEVELS, false);
   ChartSetInteger(ch, CHART_SHOW_VOLUMES, CHART_VOLUME_HIDE);
   ChartSetInteger(ch, CHART_SCALE, 2);
   ChartSetInteger(ch, CHART_SHOW_ONE_CLICK, false);

   // apply the template: this instantiates the indicator as a real chart
   // indicator, so it draws on this chart rather than on a hidden instance
   // (the template route put the indicator in its own subwindow; the
   //  ChartIndicatorAdd route keeps it on the price chart, so use that)
   int ih = iCustom(sym, per, "WolfSuperTrendFusion");
   Log("iCustom handle=" + IntegerToString(ih) + " err=" + IntegerToString(GetLastError()));
   if(ih == INVALID_HANDLE) return;

   Sleep(8000);
   bool added = false;
   for(int a = 1; a <= 5 && !added; a++)
     {
      ResetLastError();
      added = ChartIndicatorAdd(ch, 0, ih);
      Log("ChartIndicatorAdd attempt " + IntegerToString(a) + " = " + (added ? "true" : "false") +
          " err=" + IntegerToString(GetLastError()));
      if(!added) Sleep(3000);
     }
   Log("indicators on chart=" + IntegerToString(ChartIndicatorsTotal(ch, 0)));

   // the last signal comes from the indicator's own dump, so the tight view
   // can be centred on it
   int sigBar = -1;
   string fn = "wstf_signals_" + sym + "_" + EnumToString(per) + ".txt";
   string lastTime = "";
   int hf = FileOpen(fn, FILE_READ | FILE_TXT | FILE_ANSI);
   if(hf != INVALID_HANDLE)
     {
      while(!FileIsEnding(hf))
        {
         string ln = FileReadString(hf);
         if(StringLen(ln) > 10 && StringGetCharacter(ln, 4) == '.') lastTime = StringSubstr(ln, 0, 16);
        }
      FileClose(hf);
     }
   if(StringLen(lastTime) > 0) sigBar = iBarShift(sym, per, StringToTime(lastTime), false);
   Log("last signal bar index=" + IntegerToString(sigBar) + " of " + IntegerToString(Bars(sym, per)));

   ChartSetInteger(ch, CHART_SCALE, 0);
   ChartNavigate(ch, CHART_END, 0);
   ChartRedraw(ch);
   Log("ready wide");
   for(int i = 0; i < 9; i++) { Sleep(5000); ChartRedraw(ch); }

   // zoomed view: the last two signals with their SL and TP levels
   ChartSetInteger(ch, CHART_SCALE, 4);
   if(sigBar > 0) ChartNavigate(ch, 0, sigBar + 6);
   else           ChartNavigate(ch, CHART_END, -12);
   ChartRedraw(ch);
   Log("ready zoom");
   for(int i = 0; i < 150; i++) { Sleep(5000); ChartRedraw(ch); }
  }
