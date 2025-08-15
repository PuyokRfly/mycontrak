#!/bin/bash

DATE=$(date +"%Y-%m-%d_%H-%M-%S")
OUTPUT_DIR="slither_report"
mkdir -p $OUTPUT_DIR

echo "🚀 Menjalankan Slither analysis..."
slither ./contracts/EscrowPUYOK.sol --solc-remaps @openzeppelin=node_modules/@openzeppelin > $OUTPUT_DIR/slither_$DATE.txt

echo "✅ Laporan tersimpan di: $OUTPUT_DIR/slither_$DATE.txt"
