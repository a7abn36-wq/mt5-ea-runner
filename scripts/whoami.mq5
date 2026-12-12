//+------------------------------------------------------------------+
//| whoami.mq5 - writes the connected account and symbol count to     |
//| MQL5/Files/who.txt so the runner can prove a logged-in account    |
//| exists before the Strategy Tester is started.                     |
//+------------------------------------------------------------------+
void OnStart()
{
   int h = FileOpen("who.txt", FILE_WRITE | FILE_TXT | FILE_ANSI);
   if(h == INVALID_HANDLE)
   {
      Print("whoami: cannot open who.txt, error ", GetLastError());
      return;
   }
   FileWrite(h, "login=" + IntegerToString((long)AccountInfoInteger(ACCOUNT_LOGIN)));
   FileWrite(h, "server=" + AccountInfoString(ACCOUNT_SERVER));
   FileWrite(h, "company=" + AccountInfoString(ACCOUNT_COMPANY));
   FileWrite(h, "currency=" + AccountInfoString(ACCOUNT_CURRENCY));
   FileWrite(h, "symbols=" + IntegerToString(SymbolsTotal(false)));
   FileWrite(h, "xauusd=" + (SymbolSelect("XAUUSD", true) ? "yes" : "no"));
   FileClose(h);
}
