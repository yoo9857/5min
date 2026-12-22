# 그림을 4배로 키운다: bash store/web_kv/up4.sh b_0 b_1 …  (store/web_kv/<이름>.png → <이름>_x4.png)
for n in "$@"; do
	"/c/Users/hanbi/AppData/Local/Programs/realesrgan-ncnn-vulkan/realesrgan-ncnn-vulkan.exe" -i "C:/5min/store/web_kv/$n.png" -o "C:/5min/store/web_kv/${n}_x4.png" -n realesrgan-x4plus-anime -s 4 2>&1 | tail -1
done
