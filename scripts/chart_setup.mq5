//+------------------------------------------------------------------+
//| chart_setup: put XAUUSD on a chart, apply the Wolf SuperTrend     |
//| Fusion indicator and keep the chart alive for the screenshot job. |
//| Reads MQL5\Files\chart.cfg  (symbol=..., period=...)              |
//+------------------------------------------------------------------+
input string InpCfg = "chart.cfg";

void OnStart()
  {
   string sym = "XAUUSD";
   ENUM_TIMEFRAMES per = PERIOD_M15;
   int hc = FileOpen(InpCfg, FILE_READ | FILE_TXT | FILE_ANSI);
   if(hc != INVALID_HANDLE)
     {
      while(!FileIsEnding(hc))
        {
         string ln = FileReadString(hc);
         if(StringFind(ln, "symbol=") == 0) sym = StringSubstr(ln, 7);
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
   Print("chart_setup ", sym, " ", EnumToString(per));

   ChartSetSymbolPeriod(0, sym, per);
   int w = 0;
   while(Bars(sym, per) < 400 && w < 180) { Sleep(1000); w++; }
   Print("bars ", Bars(sym, per), " after ", w, "s");

   ChartSetInteger(0, CHART_MODE, CHART_CANDLES);
   ChartSetInteger(0, CHART_COLOR_BACKGROUND, C'15,14,23');
   ChartSetInteger(0, CHART_COLOR_FOREGROUND, clrWhite);
   ChartSetInteger(0, CHART_COLOR_GRID, C'35,35,55');
   ChartSetInteger(0, CHART_SHOW_GRID, false);
   ChartSetInteger(0, CHART_COLOR_CHART_UP, C'45,45,65');
   ChartSetInteger(0, CHART_COLOR_CHART_DOWN, C'45,45,65');
   ChartSetInteger(0, CHART_COLOR_CANDLE_BULL, C'45,45,65');
   ChartSetInteger(0, CHART_COLOR_CANDLE_BEAR, C'45,45,65');
   ChartSetInteger(0, CHART_SHOW_OHLC, false);
   ChartSetInteger(0, CHART_SHOW_PERIOD_SEP, false);
   ChartSetInteger(0, CHART_SHOW_TRADE_LEVELS, false);
   ChartSetInteger(0, CHART_SHOW_VOLUMES, CHART_VOLUME_HIDE);
   ChartSetInteger(0, CHART_SCALE, 2);

   int ih = iCustom(sym, per, "WolfSuperTrendFusion");
   string st = "iCustom handle=" + IntegerToString(ih);
   if(ih != INVALID_HANDLE)
     {
      if(ChartIndicatorAdd(0, 0, ih)) st += " added";
      else st += " add-failed " + IntegerToString(GetLastError());
     }
   else st += " invalid " + IntegerToString(GetLastError());
   Print(st);
   int hs = FileOpen("chart_status.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(hs != INVALID_HANDLE) { FileWrite(hs, st); FileWrite(hs, "symbol=" + sym + " period=" + EnumToString(per)); FileClose(hs); }

   ChartNavigate(0, CHART_END, 0);
   ChartRedraw(0);

   // stay alive so the screenshot job can capture the rendered chart
   for(int i = 0; i < 150; i++) { Sleep(5000); ChartRedraw(0); }
  }
