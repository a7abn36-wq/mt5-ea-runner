//+------------------------------------------------------------------+
//| SpreadStats.mq5                                                   |
//| Runs inside the Strategy Tester over the same window and records  |
//| the spread of every tick it sees, so the feed's own spread can be |
//| reported instead of guessed.                                      |
//| Writes spreadstats.txt into the terminal Common\Files folder.     |
//+------------------------------------------------------------------+
double g_sum = 0.0;
double g_min = 1e12;
double g_max = 0.0;
long   g_cnt = 0;

int OnInit()
{
   return(INIT_SUCCEEDED);
}

void OnTick()
{
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(ask <= 0 || bid <= 0 || ask < bid) return;
   double sp = (ask - bid) / _Point;
   g_sum += sp;
   if(sp < g_min) g_min = sp;
   if(sp > g_max) g_max = sp;
   g_cnt++;
}

void OnDeinit(const int reason)
{
   int h = FileOpen("spreadstats.txt", FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
   if(h == INVALID_HANDLE) return;
   FileWrite(h, "symbol=" + _Symbol);
   FileWrite(h, StringFormat("samples=%I64d", g_cnt));
   if(g_cnt > 0)
   {
      FileWrite(h, StringFormat("avg_points=%.2f", g_sum / (double)g_cnt));
      FileWrite(h, StringFormat("min_points=%.2f", g_min));
      FileWrite(h, StringFormat("max_points=%.2f", g_max));
      FileWrite(h, StringFormat("point=%.5f", _Point));
      FileWrite(h, StringFormat("avg_price=%.4f", g_sum / (double)g_cnt * _Point));
   }
   FileClose(h);
}
