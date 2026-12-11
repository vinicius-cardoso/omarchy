#!/usr/bin/env bash
# Prints one JSON line with raw CPU, RAM and NVIDIA GPU readings.
# CPU usage is a delta, so the widget keeps the previous jiffies itself.
read -r _ u n s i w q sq st _ < /proc/stat
cpu_total=$((u + n + s + i + w + q + sq + st))
cpu_idle=$((i + w))

cpu_temp=0
for h in /sys/class/hwmon/hwmon*; do
  case "$(cat "$h/name" 2>/dev/null)" in
    k10temp|coretemp|zenpower) cpu_temp=$(cat "$h/temp1_input" 2>/dev/null || echo 0); break ;;
  esac
done

sum=0; max=0; cnt=0
for f in /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq; do
  v=$(<"$f"); sum=$((sum + v)); cnt=$((cnt + 1)); (( v > max )) && max=$v
done
avg=$(( cnt > 0 ? sum / cnt : 0 ))
cpu_max_rated=$(cat /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null || echo 0)

cpu_name=$(awk -F': ' '/^model name/{print $2; exit}' /proc/cpuinfo | tr -d '"\\' | sed 's/ *$//')
mem_total=$(awk '/^MemTotal:/{print $2}' /proc/meminfo)
mem_avail=$(awk '/^MemAvailable:/{print $2}' /proc/meminfo)

gpu=""
if command -v nvidia-smi >/dev/null; then
  gpu=$(nvidia-smi --query-gpu=name,temperature.gpu,utilization.gpu,clocks.gr,clocks.max.gr,clocks.mem,power.draw,power.limit,memory.used,memory.total,fan.speed \
    --format=csv,noheader,nounits 2>/dev/null | head -1 | tr -d '"\\')
fi

printf '{"cpuName":"%s","cpuTotal":%s,"cpuIdle":%s,"cpuTemp":%s,"cpuFreqAvg":%s,"cpuFreqMax":%s,"cpuFreqRated":%s,"cpuThreads":%s,"memTotal":%s,"memAvail":%s,"gpu":"%s"}\n' \
  "$cpu_name" "$cpu_total" "$cpu_idle" "${cpu_temp:-0}" "$avg" "$max" "${cpu_max_rated:-0}" "$cnt" "${mem_total:-0}" "${mem_avail:-0}" "$gpu"
