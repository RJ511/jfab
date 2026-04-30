@echo off
title Jfab Local

cd /d C:\Users\ricardo.vieira\JFAB\jfab\

powershell -WindowStyle Hidden -Command "Start-Process cmd -ArgumentList '/c cd /d C:\Users\ricardo.vieira\JFAB\jfab\tools && dart run db_server.dart' -WindowStyle Hidden"
Rem powershell -WindowStyle Hidden -Command "Start-Process cmd -ArgumentList '/c cd /d C:\Users\ricardo.vieira\JFAB\jfab\ && flutter run -d web-server --web-hostname 127.0.0.1 --web-port 7357' -WindowStyle Hidden"

Rem start http://127.0.0.1:7357

exit