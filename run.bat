@echo off
chcp 65001 >nul
echo ===================================================
echo [*] 欢迎使用 Restormer 图像去噪演示系统
echo [*] 提示: 网页端启动后，如需关闭服务，请在此窗口按 Ctrl+C
echo ===================================================

echo [*] 正在激活专属运行环境 (restormer_env)...
call conda activate restormer_env
if %errorlevel% neq 0 (
    echo [!] 严重错误: 无法激活 restormer_env。
    echo [!] 请确认 install.bat 是否已成功执行完毕。
    pause
    exit /b
)

echo [*] 环境激活成功！正在拉起 Gradio Web 服务...
echo [*] 请注意查看下方输出的 Local URL (通常为 http://127.0.0.1:7860)
echo ---------------------------------------------------

python app_Restormer.py

echo ---------------------------------------------------
echo [*] 服务已安全关闭。
pause