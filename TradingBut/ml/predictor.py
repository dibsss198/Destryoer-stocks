import json
import numpy as np
from sklearn.ensemble import RandomForestRegressor

# -----------------------------
# LOAD DATA FROM LUA
# -----------------------------
with open("data.json", "r") as f:
    prices = json.load(f)

prices = np.array(prices)

# -----------------------------
# CREATE DATASET
# -----------------------------
window_size = 10

X = []
y = []

for i in range(len(prices) - window_size - 1):
    X.append(prices[i:i+window_size])
    y.append(prices[i+window_size])

X = np.array(X)
y = np.array(y)

# -----------------------------
# TRAIN MODEL
# -----------------------------
model = RandomForestRegressor(n_estimators=100)
model.fit(X, y)

# -----------------------------
# PREDICT NEXT PRICE
# -----------------------------
last_window = prices[-window_size:].reshape(1, -1)
prediction = model.predict(last_window)[0]

current_price = prices[-1]

# -----------------------------
# SIGNAL LOGIC
# -----------------------------
if prediction > current_price:
    signal = "BUY"
else:
    signal = "SELL"

# -----------------------------
# SAVE RESULT FOR LUA
# -----------------------------
output = {
    "prediction": float(prediction),
    "current": float(current_price),
    "signal": signal
}

with open("prediction.json", "w") as f:
    json.dump(output, f)

print("Prediction:", output)