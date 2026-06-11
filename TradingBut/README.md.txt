# StockAI

A technical analysis and trading strategy simulator built with LOVE2D and Lua.

## Requirements
- LOVE2D 11.5+
- Python 3.11+ (optional, for ML backend)

## Run

```bash
love .
```

## Optional ML Backend

```bash
cd ml
pip install -r requirements.txt
python predictor.py
```

## Features
- SMA / EMA
- RSI / MACD
- Weighted signal scoring
- Position simulator
- Trade logging
- Optional Python ML integration