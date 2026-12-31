#!/bin/bash
# Kullanım: create-simulator.sh "<cihaz adı>" [runtime parçası, ör. iOS-18]
# İstenen cihazı en yeni uygun iOS sürümüyle oluşturur ve UDID'sini yazar.
set -euo pipefail
device="$1"
version="${2:-iOS-}"

runtime=$(xcrun simctl list runtimes available -j \
  | jq -r --arg v "$version" '[.runtimes[] | select(.identifier | contains($v))] | sort_by(.version | split(".") | map(tonumber)) | last | .identifier // empty')
if [ -z "$runtime" ]; then
  echo "::error::$version simülatörü bulunamadı." >&2
  xcrun simctl list runtimes >&2
  exit 1
fi
echo "Simülatör: $device, $runtime" >&2
xcrun simctl create "CI $device" "$device" "$runtime"
