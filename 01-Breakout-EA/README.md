# Project 01 - M5 Breakout EA

## Overview

An Expert Advisor developed in MQL5 that trades breakouts above the highest high of the previous 20 closed candles.

## Strategy Rules

- Timeframe: M5
- Breakout period: 20 candles
- Stop Loss: Lowest low of the previous 10 closed candles
- Stop Loss buffer: Configurable points
- Take Profit: Based on a configurable Risk/Reward ratio

## Risk Management

- Default risk per trade: 1%
- Dynamic position sizing
- Broker volume validation
- Magic Number position identification

## Current Status

Experimental.

Initial backtesting showed a negative return. Further research and strategy improvements are required.

## Files

- `test1.mq5` - Main Expert Advisor source code

## Disclaimer

Educational purposes only. No guaranteed profitability.
