#!/usr/bin/env bash
# Bitcoin in US dollars from Kraken's public market data API (no account,
# no key). Prints one JSON line, or {"error": "..."} when a request fails.
#
#   btc.sh price    live price, 24h change, high, low and volume (2 requests)
#   btc.sh history  reference prices and averages for the card (3 requests)
set -o pipefail
api="https://api.kraken.com/0/public"

get() {
  curl -sf --proto '=https' --max-time 10 --max-filesize 2000000 "$api/$1"
}

fail() { printf '{"error":"%s"}\n' "$1"; exit 0; }

# Kraken answers {"error": [], "result": {"XXBTZUSD": ...}}; pull out the pair.
pair='if (.error | length) > 0 then error("api") else .result | to_entries | map(select(.key != "last"))[0].value end'

now=$(date +%s)
case "${1:-price}" in
  price)
    ticker=$(get "Ticker?pair=XBTUSD") || fail "network"
    hourly=$(get "OHLC?pair=XBTUSD&interval=60&since=$((now - 26 * 3600))") || fail "network"
    jq -cn --argjson t "$ticker" --argjson h "$hourly" --argjson now "$now" "
      (\$t | $pair) as \$tk | (\$h | $pair) as \$hr |
      (\$tk.c[0] | tonumber) as \$price |
      ([\$hr[] | select(.[0] <= \$now - 86400)] | last // \$hr[0]) as \$ago |
      {
        price: \$price,
        change24: ((\$price / (\$ago[1] | tonumber) - 1) * 100),
        high24: (\$tk.h[1] | tonumber),
        low24: (\$tk.l[1] | tonumber),
        volume24: (\$tk.v[1] | tonumber),
        time: \$now
      }" 2>/dev/null || fail "parse"
    ;;
  history)
    hourly=$(get "OHLC?pair=XBTUSD&interval=60") || fail "network"
    daily=$(get "OHLC?pair=XBTUSD&interval=1440") || fail "network"
    weekly=$(get "OHLC?pair=XBTUSD&interval=10080") || fail "network"
    year_start=$(date -u -d "$(date -u +%Y)-01-01" +%s)
    jq -cn --argjson h "$hourly" --argjson d "$daily" --argjson w "$weekly" \
      --argjson now "$now" --argjson ys "$year_start" "
      (\$h | $pair) as \$hr | (\$d | $pair) as \$dy | (\$w | $pair) as \$wk |
      # Price N seconds ago: the open of the last candle that started by then.
      def at(\$rows; \$secs): ([\$rows[] | select(.[0] <= \$now - \$secs)] | last // null) | if . then (.[1] | tonumber) else null end;
      def ma(\$rows; \$n): if (\$rows | length) >= \$n then ([\$rows[-\$n:][] | .[4] | tonumber] | add / \$n) else null end;
      ([\$wk[], \$dy[] | {t: .[0], hi: (.[2] | tonumber)}] | max_by(.hi)) as \$ath |
      ([\$dy[-365:][] | .[2] | tonumber] | max) as \$hi52 |
      ([\$dy[-365:][] | .[3] | tonumber] | min) as \$lo52 |
      {
        ago: {
          d1:  at(\$hr; 86400),
          w1:  at(\$hr; 7 * 86400),
          m1:  at(\$dy; 30 * 86400),
          m3:  at(\$dy; 91 * 86400),
          ytd: ([\$dy[] | select(.[0] == \$ys)][0] // null | if . then (.[1] | tonumber) else null end),
          y1:  at(\$dy; 365 * 86400),
          y5:  at(\$wk; 1826 * 86400)
        },
        ma50d: ma(\$dy; 50),
        ma200d: ma(\$dy; 200),
        ma200w: ma(\$wk; 200),
        ath: \$ath.hi,
        athTime: \$ath.t,
        high52w: \$hi52,
        low52w: \$lo52,
        time: \$now
      }" 2>/dev/null || fail "parse"
    ;;
  *) fail "usage" ;;
esac
