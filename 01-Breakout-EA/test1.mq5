
 //+------------------------------------------------------------------+
 //|                                                     test1.mq5    |
 //| M5 Breakout EA - Risk Management                                |
 //+------------------------------------------------------------------+
 #property strict
 #property version "1.10"

 #include <Trade/Trade.mqh>

 CTrade trade;

 input int BreakoutCandles = 20;
 input int StopLossCandles = 10;
 input int StopBufferPoints = 10;
 input double RiskPercent = 1.0;
 input double RewardRiskRatio = 2.0;
 input long MagicNumber = 123456;
 input int DeviationPoints = 20;

 datetime lastEntryBarTime = 0;
 datetime lastNoBreakoutLogBar = 0;

 // بررسی پوزیشن‌های باز متعلق به همین ربات
 bool HasMyOpenPosition()
 {
    for(int i = PositionsTotal() - 1; i >= 0; i--)
    {
       ulong ticket = PositionGetTicket(i);
       if(ticket == 0)
          continue;

       if(!PositionSelectByTicket(ticket))
          continue;

       if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
          PositionGetInteger(POSITION_MAGIC) == MagicNumber)
          return true;
    }

    return false;
 }

 // گرد کردن حجم به پایین بر اساس محدودیت بروکر
 double NormalizeVolumeDown(double volume)
 {
    double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
    double minVolume = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
    double maxVolume = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

    if(step <= 0 || minVolume <= 0 || maxVolume <= 0)
       return 0.0;

    volume = MathMin(volume, maxVolume);
    volume = MathFloor((volume + 1e-12) / step) * step;

    int digits = 0;
    double testStep = step;

    while(digits < 8 &&
          MathAbs(testStep - MathRound(testStep)) > 1e-8)
    {
       testStep *= 10.0;
       digits++;
    }

    volume = NormalizeDouble(volume, digits);

    // اگر حجم از حداقل بروکر کمتر باشد، معامله نمی‌کنیم.
    if(volume < minVolume)
       return 0.0;

    return volume;
 }

 // محاسبه حجم با ریسک درصدی از موجودی
 double CalculateRiskVolume(double entryPrice, double stopLoss)
 {
    double balance = AccountInfoDouble(ACCOUNT_BALANCE);
    double riskMoney = balance * RiskPercent / 100.0;

    if(balance <= 0 || riskMoney <= 0)
       return 0.0;

    double profitForOneLot = 0.0;
    ResetLastError();

    if(!OrderCalcProfit(ORDER_TYPE_BUY, _Symbol, 1.0,
                        entryPrice, stopLoss, profitForOneLot))
    {
       Print("OrderCalcProfit failed: ", GetLastError());
       return 0.0;
    }

    double lossForOneLot = MathAbs(profitForOneLot);

    if(lossForOneLot <= 0)
       return 0.0;

    double rawVolume = riskMoney / lossForOneLot;

    double minVolume = SymbolInfoDouble(
       _Symbol,
       SYMBOL_VOLUME_MIN
    );
   
    double volumeStep = SymbolInfoDouble(
       _Symbol,
       SYMBOL_VOLUME_STEP
    );
   
    double volume = NormalizeVolumeDown(rawVolume);
   
    if(volume <= 0)
    {
       Print("VOLUME TOO LOW | TRADE SKIPPED");
       Print("Symbol: ", _Symbol);
       Print("Balance: ", balance);
       Print("Risk Money: ", riskMoney);
       Print("Raw Volume: ", rawVolume);
       Print("Minimum Volume: ", minVolume);
       Print("Volume Step: ", volumeStep);
   
       return 0.0;
    }

    Print("Balance: ", balance,
          " | Risk money: ", riskMoney,
          " | Volume: ", volume);

    return volume;
 }

 // راه‌اندازی اکسپرت
 int OnInit()
 {
    if(BreakoutCandles < 1 ||
       StopLossCandles < 1 ||
       RiskPercent <= 0 ||
       RiskPercent > 100 ||
       RewardRiskRatio <= 0 ||
       StopBufferPoints < 0)
    {
       Print("Invalid input parameters.");
       return INIT_PARAMETERS_INCORRECT;
    }

    trade.SetExpertMagicNumber((ulong)MagicNumber);
    trade.SetDeviationInPoints(DeviationPoints);
    trade.SetTypeFillingBySymbol(_Symbol);

    Print("EA initialized on ", _Symbol, " | M5");
    return INIT_SUCCEEDED;
 }

 // منطق اصلی ربات
 void OnTick()
 {
    int requiredBars =
       (int)MathMax(BreakoutCandles, StopLossCandles) + 2;

    if(Bars(_Symbol, PERIOD_M5) < requiredBars)
       return;

    datetime currentBarTime = iTime(_Symbol, PERIOD_M5, 0);

    if(currentBarTime == 0)
       return;

    if(HasMyOpenPosition())
       return;

    // جلوگیری از ورود تکراری در همان کندل M5
    if(currentBarTime == lastEntryBarTime)
       return;

    // سقف 20 کندل بسته‌شده قبلی
    int highestShift = iHighest(
       _Symbol, PERIOD_M5, MODE_HIGH, BreakoutCandles, 1
    );

    if(highestShift < 0)
       return;

    double breakoutHigh = iHigh(
       _Symbol, PERIOD_M5, highestShift
    );

    double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
    double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
    double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT);

    // بررسی شکست سقف 20 کندل
    if(bid <= breakoutHigh)
    {
       if(lastNoBreakoutLogBar != currentBarTime)
       {
          Print("NO BREAKOUT | ",
                "Symbol: ", _Symbol,
                " | Current Bid: ", DoubleToString(bid, _Digits),
                " | Previous High: ", DoubleToString(breakoutHigh, _Digits),
                " | Difference: ",
                DoubleToString((breakoutHigh - bid) / point, 1),
                " points");
   
          lastNoBreakoutLogBar = currentBarTime;
       }
   
       return;
    }

Print("BREAKOUT DETECTED! | Symbol: ", _Symbol);
    

Print("================================");
Print("BREAKOUT DETECTED!");
Print("Bid: ", bid);
Print("Previous High: ", breakoutHigh);
Print("================================");

    // ورود فقط پس از عبور قیمت از سقف قبلی
    if(bid <= breakoutHigh)
       return;

    // کف 10 کندل بسته‌شده اخیر
    int lowestShift = iLowest(
       _Symbol, PERIOD_M5, MODE_LOW, StopLossCandles, 1
    );

    if(lowestShift < 0)
       return;

    double swingLow = iLow(_Symbol, PERIOD_M5, lowestShift);

    double sl = NormalizeDouble(
       swingLow - StopBufferPoints * point, _Digits
    );

    double entry = ask;

    if(swingLow <= 0 || sl >= entry)
    {
       Print("Invalid SL. Trade skipped.");
       return;
    }

    double riskDistance = entry - sl;

    double tp = NormalizeDouble(
       entry + riskDistance * RewardRiskRatio, _Digits
    );

    // بررسی حداقل فاصله مجاز SL و TP نزد بروکر
    long stopsLevel = SymbolInfoInteger(
       _Symbol, SYMBOL_TRADE_STOPS_LEVEL
    );

    double minDistance = stopsLevel * point;

    if((bid - sl) < minDistance ||
       (tp - bid) < minDistance)
    {
       Print("SL/TP inside broker stop level. Trade skipped.");
       return;
    }

    // حجم بر اساس ریسک یک درصدی موجودی
    double volume = CalculateRiskVolume(entry, sl);

    if(volume <= 0)
       return;

    Print("Breakout: ", breakoutHigh,
          " | Bid: ", bid,
          " | Entry: ", entry,
          " | SL: ", sl,
          " | TP: ", tp,
          " | Volume: ", volume);

    ResetLastError();

    bool sent = trade.Buy(
       volume,
       _Symbol,
       0.0,
       sl,
       tp,
       "M5 20-candle breakout"
    );

    uint retcode = trade.ResultRetcode();

    if(sent &&
       (retcode == TRADE_RETCODE_DONE ||
        retcode == TRADE_RETCODE_PLACED ||
        retcode == TRADE_RETCODE_DONE_PARTIAL))
    {
       lastEntryBarTime = currentBarTime;

       Print("BUY accepted | ",
             trade.ResultRetcodeDescription(),
             " | Deal: ", trade.ResultDeal(),
             " | Order: ", trade.ResultOrder());
    }
    else
    {
       Print("BUY failed | Retcode: ", retcode,
             " | ", trade.ResultRetcodeDescription(),
             " | Error: ", GetLastError());
    }
 }

 void OnDeinit(const int reason)
 {
    Print("EA stopped. Reason: ", reason);
 }
