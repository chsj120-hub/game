@echo off
chcp 65001 >nul
rem 게임을 그냥 실행합니다 (시작 화면부터).
start "" "C:\Users\USER\AppData\Local\Programs\Godot\Godot_v4.7.2-stable_win64.exe" --path "%~dp0."