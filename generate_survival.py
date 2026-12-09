# -*- coding: utf-8 -*-
"""
サバイバル（仮想トレード）モード用のチャートデータ生成スクリプト。

JPXの銘柄一覧から流動性の高い銘柄を選び、約10年分の日足を1つのバイナリにまとめる。
各銘柄の日足には、generate_quiz.py と同じ検出関数で見つけたパターン出現日（サイン）も付ける。
（検出関数は判定日までの足だけを使うので、プレイ中にその日を迎えた時点で表示してよい。
  クイズと違い「その後どうなったか」で選別はしないので、外れるサインも含まれる）

使い方: python generate_survival.py（yfinance で約900銘柄×10年を取得するので数分かかる）

出力: SakataChartQuiz/survival_market.bin（raw DEFLATE圧縮。Swift側は NSData.decompressed(using: .zlib) で展開）

形式（リトルエンディアン、展開後）:
  magic "SKSV" / version u32 / patternCount u16
  patternCount × { name: u8長+UTF-8, direction: u8 (1=上昇サイン, 0=下落サイン) }
  stockCount u32
  stockCount × {
    ticker: u8長+UTF-8, name: u16長+UTF-8, candleCount u32,
    日付（1970-01-01からの日数）・始値・高値・安値・終値（いずれも0.1円単位）・出来高 の6列 × candleCount
      （各列 int32 の差分符号化。先頭は値そのもの）
    signalCount u32, signalCount × { 足のインデックス差分 u16, パターン番号 u8 }
  }
"""

import argparse
import io
import os
import struct
import time
import zlib

import pandas as pd
import requests
import yfinance as yf

import generate_quiz as gq

# ========== 設定 ==========
STOCK_COUNT = 300
PERIOD = "10y"
MIN_CANDLES = 1500            # 約6年未満の銘柄は除外
MIN_MEDIAN_CLOSE = 300        # 直近3年の終値の中央値（円）
MAX_MEDIAN_CLOSE = 6000       # 100株で60万円以下に収まる銘柄にする（初期資金100万円）
TURNOVER_LOOKBACK = 750       # 売買代金で並べるときに見る直近の本数（約3年）
SCALES = ["TOPIX Core30", "TOPIX Large70", "TOPIX Mid400", "TOPIX Small 1"]
SIGNAL_GAP = 20               # 同じパターンのサインはこの本数に1回まで
BATCH_SIZE = 100
OUTPUT_PATH = "SakataChartQuiz/survival_market.bin"
# ==========================

EPOCH = pd.Timestamp("1970-01-01")


def get_candidates():
    print("JPXから銘柄一覧を取得中...")
    resp = requests.get(gq.JPX_LIST_URL, timeout=60)
    resp.raise_for_status()
    df = pd.read_excel(io.BytesIO(resp.content))
    df.columns = [str(c).strip() for c in df.columns]
    df = df[df["市場・商品区分"].isin(gq.MARKETS)]
    df = df[df["規模区分"].astype(str).str.strip().isin(SCALES)]
    df["コード"] = df["コード"].astype(str).str.strip()
    tickers = (df["コード"] + ".T").tolist()
    names = dict(zip(df["コード"] + ".T", df["銘柄名"].astype(str).str.strip()))
    print(f"候補銘柄数: {len(tickers)}")
    return tickers, names


def download_all(tickers):
    frames = {}
    for i in range(0, len(tickers), BATCH_SIZE):
        batch = tickers[i:i + BATCH_SIZE]
        print(f"  取得 {i + 1}〜{i + len(batch)} / {len(tickers)}")
        for attempt in range(3):
            try:
                raw = yf.download(batch, period=PERIOD, interval="1d", group_by="ticker",
                                  auto_adjust=False, threads=True, progress=False)
                break
            except Exception as e:
                print(f"    取得失敗（{attempt + 1}回目）: {e}")
                time.sleep(5)
        else:
            continue
        for t in batch:
            try:
                df = raw[t] if len(batch) > 1 else raw
                if isinstance(df.columns, pd.MultiIndex):
                    df.columns = df.columns.get_level_values(0)
                df = df.dropna(subset=["Open", "High", "Low", "Close", "Volume"])
                df = df[(df["Open"] > 0) & (df["High"] > 0) & (df["Low"] > 0) & (df["Close"] > 0)]
                # Yahoo は年末年始や祝日も出来高0・値動きなしの足として返すので、休場日として除く
                df = df[df["Volume"] > 0]
                if len(df) >= MIN_CANDLES:
                    frames[t] = df
            except Exception:
                continue
        time.sleep(1)
    return frames


def select_stocks(frames):
    scored = []
    for t, df in frames.items():
        recent = df.iloc[-TURNOVER_LOOKBACK:]
        median_close = float(recent["Close"].median())
        if not (MIN_MEDIAN_CLOSE <= median_close <= MAX_MEDIAN_CLOSE):
            continue
        turnover = float((recent["Close"] * recent["Volume"]).median())
        scored.append((turnover, t))
    scored.sort(reverse=True)
    chosen = sorted(t for _, t in scored[:STOCK_COUNT])
    print(f"条件を満たす銘柄: {len(scored)} → {len(chosen)} 銘柄を採用")
    return chosen


def detect_raw_signals(df):
    """全パターンの検出結果。クイズと同じく売買代金が少ない日は除く"""
    closes, volumes = df["Close"].values, df["Volume"].values
    signals = []
    for p_index, pat in enumerate(gq.PATTERNS):
        try:
            for idx in pat["detect"](df):
                if gq.has_sufficient_turnover(closes[idx], volumes[idx]):
                    signals.append((int(idx), p_index))
        except Exception as e:
            print(f"    {pat['name']} の検出で例外: {e}")
    return signals


def thin_signals(signals, frequency):
    """プレイ中に毎日のようにサインが出ないよう間引く。
    同じパターンは SIGNAL_GAP 本に1回まで、1日に複数出たら珍しいパターンを1つだけ残す"""
    last_seen = {}
    kept = []
    for idx, p_index in sorted(signals):
        if idx - last_seen.get(p_index, -SIGNAL_GAP) < SIGNAL_GAP:
            continue
        last_seen[p_index] = idx
        kept.append((idx, p_index))
    best = {}
    for idx, p_index in kept:
        if idx not in best or frequency[p_index] < frequency[best[idx]]:
            best[idx] = p_index
    return sorted(best.items())


def pack_str(s, length_fmt):
    b = s.encode("utf-8")
    return struct.pack(length_fmt, len(b)) + b


def pack_deltas(values):
    out = []
    prev = 0
    for v in values:
        out.append(v - prev)
        prev = v
    return struct.pack(f"<{len(out)}i", *out)


def encode_stock(ticker, name, df, signals):
    days = [int((ts.tz_localize(None) if ts.tzinfo else ts).normalize().value // 86_400_000_000_000)
            for ts in df.index]
    prices = {col: [int(round(float(v) * 10)) for v in df[col].values]
              for col in ["Open", "High", "Low", "Close"]}
    volumes = [min(int(v), 2**31 - 1) for v in df["Volume"].values]

    buf = bytearray()
    buf += pack_str(ticker.replace(".T", ""), "<B")
    buf += pack_str(name, "<H")
    buf += struct.pack("<I", len(df))
    buf += pack_deltas(days)
    for col in ["Open", "High", "Low", "Close"]:
        buf += pack_deltas(prices[col])
    buf += pack_deltas(volumes)

    buf += struct.pack("<I", len(signals))
    prev = 0
    for idx, p_index in signals:
        buf += struct.pack("<HB", idx - prev, p_index)
        prev = idx
    return bytes(buf)


def main():
    tickers, names = get_candidates()
    frames = download_all(tickers)
    chosen = select_stocks(frames)

    payload = bytearray(b"SKSV")
    payload += struct.pack("<I", 1)
    payload += struct.pack("<H", len(gq.PATTERNS))
    for pat in gq.PATTERNS:
        payload += pack_str(pat["name"], "<B")
        payload += struct.pack("<B", 1 if pat["direction"] == "bullish" else 0)
    payload += struct.pack("<I", len(chosen))

    raw_signals = {t: detect_raw_signals(frames[t]) for t in chosen}
    frequency = [0] * len(gq.PATTERNS)
    for signals in raw_signals.values():
        for _, p_index in signals:
            frequency[p_index] += 1

    total_candles = 0
    total_signals = 0
    for n, t in enumerate(chosen, 1):
        df = frames[t]
        signals = thin_signals(raw_signals[t], frequency)
        payload += encode_stock(t, names.get(t, t), df, signals)
        total_candles += len(df)
        total_signals += len(signals)
        if n % 50 == 0:
            print(f"  エンコード {n}/{len(chosen)}")

    compressor = zlib.compressobj(9, zlib.DEFLATED, -15)  # raw DEFLATE（Apple の COMPRESSION_ZLIB 形式）
    data = compressor.compress(bytes(payload)) + compressor.flush()
    with open(OUTPUT_PATH, "wb") as f:
        f.write(data)
    print(f"\n{len(chosen)} 銘柄 / 足 {total_candles:,} 本 / サイン {total_signals:,} 件")
    print(f"展開後 {len(payload) / 1e6:.1f} MB → 圧縮後 {len(data) / 1e6:.1f} MB → {OUTPUT_PATH}")


if __name__ == "__main__":
    argparse.ArgumentParser(description="サバイバルモード用チャートデータ生成").parse_args()
    main()
