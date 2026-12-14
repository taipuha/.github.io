@echo off
chcp 65001 >nul
setlocal
rem ===========================================================================
rem  gmod-auto.cmd -- ОДИН файл: полностью автоматический тест Garry's Mod.
rem
rem  Что делает сам, без твоего участия:
rem    1) находит Garry's Mod (Steam + libraryfolders.vdf);
rem    2) запоминает исходные autoexec.cfg/config.cfg (снимок "до всего")
rem       и делает бэкап в Документы\GMod-FPS-Backups\auto-...;
rem    3) 4 раза запускает игру в локальную gm_construct, каждый раз с новым
rem       профилем: как сейчас / High+потоки / High+потоки авто / High+лимит 120;
rem    4) в каждом запуске игра сама крутит камеру, бегает по кругу, ставит
rem       30 пропов, 12 с меряет FPS на пустой карте и 12 с — с пропами,
rem       пишет отчёт и сама выходит (quit);
rem    5) собирает сравнительную таблицу, кладёт её на Рабочий стол и
rem       копирует в буфер обмена;
rem    6) убирает временный lua-скрипт и возвращает ТВОИ исходные настройки.
rem
rem  Права администратора НЕ нужны. Реестр не изменяется. Аддоны не удаляются.
rem  Файл полностью автономный (всё внутри), рядом ничего не нужно.
rem ===========================================================================
set "GMODTOOL_SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s = Get-Content -LiteralPath $env:GMODTOOL_SELF -Raw -Encoding UTF8; $m = '--' + 'ps' + '--'; $i = $s.IndexOf($m); if ($i -lt 0) { Write-Host 'marker not found'; exit 1 }; $code = $s.Substring($i + $m.Length); & ([scriptblock]::Create($code))"
set "RC=%errorlevel%"
pause
exit /b %RC%
--ps--
$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }

$RunId = ''
$LuaB64 = 'LS1bWy0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KICB6el9nbW9kX2Zwc19hdXRvdGVzdC5sdWEg4oCUIHNoYXJlZCBhdXRvcnVuICjQutC70LjQtdC90YIgKyDRgdC10YDQstC10YApCiAg0JLRgNC10LzQtdC90L3Ri9C5INGE0LDQudC7INCw0LLRgtC+LdGC0LXRgdGC0LA6IGdtb2QtYXV0by5jbWQg0LrQu9Cw0LTRkdGCINC10LPQviDQsgogIGdhcnJ5c21vZFxsdWFcYXV0b3J1blwsINC30LDQv9GD0YHQutCw0LXRgiDQuNCz0YDRgyDQvdC10YHQutC+0LvRjNC60L4g0YDQsNC3INGBINGA0LDQt9C90YvQvNC4INC/0YDQvtGE0LjQu9GP0LzQuCwKICDQt9Cw0YLQtdC8INGD0LTQsNC70Y/QtdGCLgoKICDQodGG0LXQvdCw0YDQuNC5INC+0LTQvdC+0LPQviDQt9Cw0L/Rg9GB0LrQsCAo0L7QtNC40L3QsNC60L7QstGL0Lkg0LrQsNC20LTRi9C5INGA0LDQtyk6CiAgICAqINC60LvQuNC10L3RgiDQttC00ZHRgiDQt9Cw0LPRgNGD0LfQutC4INC60LDRgNGC0Ysg0Lgg0LLQsNC70LjQtNC90L7Qs9C+IExvY2FsUGxheWVyINCyINC+0LTQuNC90L7Rh9C90L7QuSDQuNCz0YDQtTsKICAgICog0YHQtdGA0LLQtdGAINGA0LDRgdC60YDRg9GH0LjQstCw0LXRgiDQutCw0LzQtdGA0YMg0LjQs9GA0L7QutCwICjRgdC+0L7QsdGJ0LXQvdC40LUgInNwaW4iKTsKICAgICogMTIg0YHQtdC60YPQvdC0INC60LvQuNC10L3RgiDRgdGH0LjRgtCw0LXRgiBGUFMg0L3QsCDQv9GD0YHRgtC+0Lkg0LrQsNGA0YLQtSAo0Y3RgtCw0L8gZW1wdHkpOwogICAgKiDRgdC10YDQstC10YAg0YHQv9Cw0LLQvdC40YIgMzAg0LHQvtGH0LXQui3Qv9GA0L7Qv9C+0LIg0L/QtdGA0LXQtCDQuNCz0YDQvtC60L7QvCAoInNwYXduIikg0Lgg0LLQvtC00LjRgiDQuNCz0YDQvtC60LAKICAgICAg0L/QviDQutGA0YPQs9GDINGBINCy0YDQsNGJ0LXQvdC40LXQvCDQutCw0LzQtdGA0YsgKCJ3YWxrIik7CiAgICAqIDIg0YHQtdC60YPQvdC00Ysg0L3QsCDCq9GD0YHQv9C+0LrQvtC10L3QuNC1wrssINC30LDRgtC10LwgMTIg0YHQtdC60YPQvdC0INC60LvQuNC10L3RgiDRgdGH0LjRgtCw0LXRgiBGUFMgKNGN0YLQsNC/IHByb3BzKTsKICAgICog0LrQu9C40LXQvdGCINC/0LjRiNC10YIgZ2FycnlzbW9kXGRhdGFcZ21vZF9mcHNfYXV0b3Rlc3RfPHJ1bj4udHh0LCDQt9Cw0YLQtdC8INGB0LXRgNCy0LXRgNC90LDRjyDRh9Cw0YHRgtGMCiAgICAgINC30LDQstC10YDRiNCw0LXRgiDQuNCz0YDRgyDRh9C10YDQtdC3IGdhbWUuQ29uc29sZUNvbW1hbmQoInF1aXQiKSAo0LrQu9C40LXQvdGC0YHQutC40LkgUnVuQ29uc29sZUNvbW1hbmQoInF1aXQiKQogICAgICDQtNCy0LjQttC+0Log0LHQu9C+0LrQuNGA0YPQtdGCKS4KCiAg0JjQtNC10L3RgtC40YTQuNC60LDRgtC+0YAg0LfQsNC/0YPRgdC60LAgKG9yaWcgLyBoaWdoIC8gaGlnaGF1dG8gLyBoaWdoY2FwKSDRh9C40YLQsNC10YLRgdGPINC40LcKICBnYXJyeXNtb2RcZGF0YVxnbW9kX2Zwc19ydW4udHh0ICjRhNCw0LnQuyDQv9C40YjQtdGCIGdtb2QtYXV0by5jbWQpLgogINCV0YHQu9C4INGE0LDQudC70LAg0L3QtdGCIOKAlCDRgdC60YDQuNC/0YIg0L3QuNGH0LXQs9C+INC90LUg0LTQtdC70LDQtdGCICjQsdC10LfQvtC/0LDRgdC90L4g0L7RgdGC0LDQstC40YLRjCkuCi0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tXV0KCmlmIFNFUlZFUiB0aGVuCiAgICB1dGlsLkFkZE5ldHdvcmtTdHJpbmcoImdtb2RfZnBzX2F1dG90ZXN0IikKCiAgICBsb2NhbCBzcGF3bmVkID0ge30KICAgIGxvY2FsIHNwaW5UaW1lciA9ICJnbW9kX2Zwc19hdXRvdGVzdF9zcGluIgogICAgbG9jYWwgd2Fsa1RpbWVyID0gImdtb2RfZnBzX2F1dG90ZXN0X3dhbGsiCiAgICBsb2NhbCB3YWxrQ2VudGVyID0gbmlsCiAgICBsb2NhbCB3YWxrU3RhcnQgPSAwCgogICAgbG9jYWwgTU9ERUxTID0gewogICAgICAgICJtb2RlbHMvcHJvcHNfYzE3L29pbGRydW0wMDEubWRsIiwKICAgICAgICAibW9kZWxzL3Byb3BzX2MxNy9vaWxkcnVtMDAxX2V4cGxvc2l2ZS5tZGwiLAogICAgICAgICJtb2RlbHMvcHJvcHNfanVuay93b29kX2NyYXRlMDAxYS5tZGwiLAogICAgICAgICJtb2RlbHMvcHJvcHNfanVuay9nYXJiYWdlX21ldGFsY2FuMDAxYS5tZGwiLAogICAgfQoKICAgIGxvY2FsIGZ1bmN0aW9uIGNsZWFudXBQcm9wcygpCiAgICAgICAgZm9yIGkgPSAxLCAjc3Bhd25lZCBkbwogICAgICAgICAgICBsb2NhbCBlID0gc3Bhd25lZFtpXQogICAgICAgICAgICBpZiBJc1ZhbGlkKGUpIHRoZW4gZTpSZW1vdmUoKSBlbmQKICAgICAgICBlbmQKICAgICAgICBzcGF3bmVkID0ge30KICAgIGVuZAoKICAgIGxvY2FsIGZ1bmN0aW9uIHNwYXduUHJvcHMocGx5KQogICAgICAgIGNsZWFudXBQcm9wcygpCiAgICAgICAgaWYgbm90IElzVmFsaWQocGx5KSB0aGVuIHJldHVybiBlbmQKICAgICAgICBsb2NhbCBiYXNlID0gcGx5OkdldFBvcygpCiAgICAgICAgbG9jYWwgZndkID0gcGx5OkdldEFpbVZlY3RvcigpCiAgICAgICAgbG9jYWwgZmxhdCA9IFZlY3Rvcihmd2QueCwgZndkLnksIDApCiAgICAgICAgaWYgZmxhdDpMZW5ndGgoKSA8IDAuMDEgdGhlbiBmbGF0ID0gVmVjdG9yKDEsIDAsIDApIGVuZAogICAgICAgIGZsYXQ6Tm9ybWFsaXplKCkKICAgICAgICBsb2NhbCBzaWRlID0gVmVjdG9yKC1mbGF0LnksIGZsYXQueCwgMCkKCiAgICAgICAgZm9yIGkgPSAxLCAzMCBkbwogICAgICAgICAgICBsb2NhbCBhID0gKGkgLyAzMCkgKiBtYXRoLnBpICogMgogICAgICAgICAgICBsb2NhbCByYWRpdXMgPSAxNzAgKyAoaSAlIDMpICogNzAKICAgICAgICAgICAgbG9jYWwgcCA9IGJhc2UgKyBmbGF0ICogMTgwICsgc2lkZSAqIChtYXRoLmNvcyhhKSAqIHJhZGl1cykgKyBmbGF0ICogKG1hdGguc2luKGEpICogcmFkaXVzICogMC42KSArIFZlY3RvcigwLCAwLCA0MCArIChpICUgMikgKiAyNSkKICAgICAgICAgICAgbG9jYWwgdHIgPSB1dGlsLlRyYWNlTGluZSh7CiAgICAgICAgICAgICAgICBzdGFydCA9IHAgKyBWZWN0b3IoMCwgMCwgMzAwKSwKICAgICAgICAgICAgICAgIGVuZHBvcyA9IHAgLSBWZWN0b3IoMCwgMCwgNzAwKSwKICAgICAgICAgICAgICAgIG1hc2sgPSBNQVNLX1NPTElEX0JSVVNIT05MWQogICAgICAgICAgICB9KQogICAgICAgICAgICBpZiB0ci5IaXQgdGhlbiBwID0gdHIuSGl0UG9zICsgVmVjdG9yKDAsIDAsIDMwKSBlbmQKCiAgICAgICAgICAgIGxvY2FsIGUgPSBlbnRzLkNyZWF0ZSgicHJvcF9waHlzaWNzIikKICAgICAgICAgICAgaWYgSXNWYWxpZChlKSB0aGVuCiAgICAgICAgICAgICAgICBsb2NhbCBtb2RlbE9rID0gZmFsc2UKICAgICAgICAgICAgICAgIGZvciBtID0gMSwgI01PREVMUyBkbwogICAgICAgICAgICAgICAgICAgIGxvY2FsIG9rID0gcGNhbGwoZnVuY3Rpb24oKQogICAgICAgICAgICAgICAgICAgICAgICBlOlNldE1vZGVsKE1PREVMU1ttXSkKICAgICAgICAgICAgICAgICAgICBlbmQpCiAgICAgICAgICAgICAgICAgICAgaWYgb2sgYW5kIGU6R2V0TW9kZWwoKSB0aGVuIG1vZGVsT2sgPSB0cnVlIGJyZWFrIGVuZAogICAgICAgICAgICAgICAgZW5kCiAgICAgICAgICAgICAgICBpZiBtb2RlbE9rIHRoZW4KICAgICAgICAgICAgICAgICAgICBlOlNldFBvcyhwKQogICAgICAgICAgICAgICAgICAgIGxvY2FsIG9rU3Bhd24gPSBwY2FsbChmdW5jdGlvbigpIGU6U3Bhd24oKSBlbmQpCiAgICAgICAgICAgICAgICAgICAgaWYgb2tTcGF3biB0aGVuIHNwYXduZWRbI3NwYXduZWQgKyAxXSA9IGUgZW5kCiAgICAgICAgICAgICAgICBlbHNlCiAgICAgICAgICAgICAgICAgICAgZTpSZW1vdmUoKQogICAgICAgICAgICAgICAgZW5kCiAgICAgICAgICAgIGVuZAogICAgICAgIGVuZAogICAgZW5kCgogICAgbG9jYWwgZnVuY3Rpb24gc3RvcFRpbWVycygpCiAgICAgICAgdGltZXIuUmVtb3ZlKHNwaW5UaW1lcikKICAgICAgICB0aW1lci5SZW1vdmUod2Fsa1RpbWVyKQogICAgZW5kCgogICAgbG9jYWwgZnVuY3Rpb24gc3RhcnRTcGluKHBseSkKICAgICAgICBpZiBub3QgSXNWYWxpZChwbHkpIHRoZW4gcmV0dXJuIGVuZAogICAgICAgIHRpbWVyLlJlbW92ZShzcGluVGltZXIpCiAgICAgICAgdGltZXIuQ3JlYXRlKHNwaW5UaW1lciwgMC4wNSwgMCwgZnVuY3Rpb24oKQogICAgICAgICAgICBpZiBub3QgSXNWYWxpZChwbHkpIHRoZW4gdGltZXIuUmVtb3ZlKHNwaW5UaW1lcikgcmV0dXJuIGVuZAogICAgICAgICAgICBwbHk6U2V0RXllQW5nbGVzKEFuZ2xlKDAsIChDdXJUaW1lKCkgKiA3MCkgJSAzNjAsIDApKQogICAgICAgIGVuZCkKICAgIGVuZAoKICAgIGxvY2FsIGZ1bmN0aW9uIHN0YXJ0V2FsayhwbHkpCiAgICAgICAgaWYgbm90IElzVmFsaWQocGx5KSB0aGVuIHJldHVybiBlbmQKICAgICAgICB0aW1lci5SZW1vdmUoc3BpblRpbWVyKQogICAgICAgIHRpbWVyLlJlbW92ZSh3YWxrVGltZXIpCiAgICAgICAgd2Fsa0NlbnRlciA9IHBseTpHZXRQb3MoKQogICAgICAgIHdhbGtTdGFydCA9IEN1clRpbWUoKQogICAgICAgIHRpbWVyLkNyZWF0ZSh3YWxrVGltZXIsIDAuMSwgMCwgZnVuY3Rpb24oKQogICAgICAgICAgICBpZiBub3QgSXNWYWxpZChwbHkpIHRoZW4gdGltZXIuUmVtb3ZlKHdhbGtUaW1lcikgcmV0dXJuIGVuZAogICAgICAgICAgICBsb2NhbCBlbGFwc2VkID0gQ3VyVGltZSgpIC0gd2Fsa1N0YXJ0CiAgICAgICAgICAgIGlmIGVsYXBzZWQgPiAzMCB0aGVuIHRpbWVyLlJlbW92ZSh3YWxrVGltZXIpIHJldHVybiBlbmQKICAgICAgICAgICAgbG9jYWwgYSA9IChDdXJUaW1lKCkgKiAxMTApICUgMzYwCiAgICAgICAgICAgIGxvY2FsIHIgPSAxMzAKICAgICAgICAgICAgbG9jYWwgcG9zID0gd2Fsa0NlbnRlciArIFZlY3RvcihtYXRoLmNvcyhtYXRoLnJhZChhKSkgKiByLCBtYXRoLnNpbihtYXRoLnJhZChhKSkgKiByLCAwKQogICAgICAgICAgICBwbHk6U2V0UG9zKHBvcykKICAgICAgICAgICAgcGx5OlNldEV5ZUFuZ2xlcyhBbmdsZSgwLCAoQ3VyVGltZSgpICogNzApICUgMzYwLCAwKSkKICAgICAgICBlbmQpCiAgICBlbmQKCiAgICBuZXQuUmVjZWl2ZSgiZ21vZF9mcHNfYXV0b3Rlc3QiLCBmdW5jdGlvbihfLCBwbHkpCiAgICAgICAgbG9jYWwgY21kID0gbmV0LlJlYWRTdHJpbmcoKQogICAgICAgIGlmIGNtZCA9PSAic3BpbiIgdGhlbgogICAgICAgICAgICBzdGFydFNwaW4ocGx5KQogICAgICAgIGVsc2VpZiBjbWQgPT0gInNwYXduIiB0aGVuCiAgICAgICAgICAgIHNwYXduUHJvcHMocGx5KQogICAgICAgIGVsc2VpZiBjbWQgPT0gIndhbGsiIHRoZW4KICAgICAgICAgICAgc3RhcnRXYWxrKHBseSkKICAgICAgICBlbHNlaWYgY21kID09ICJjbGVhbnVwIiB0aGVuCiAgICAgICAgICAgIHN0b3BUaW1lcnMoKQogICAgICAgICAgICBjbGVhbnVwUHJvcHMoKQogICAgICAgICAgICAtLSDQktGL0YXQvtC0INC40Lcg0LjQs9GA0YsuIFJ1bkNvbnNvbGVDb21tYW5kKCJxdWl0Iikg0L3QsCDQutC70LjQtdC90YLQtSDQt9Cw0LHQu9C+0LrQuNGA0L7QstCw0L0KICAgICAgICAgICAgLS0gKENvbW1hbmQgaXMgYmxvY2tlZCEpLCDQv9C+0Y3RgtC+0LzRgyDQstGL0YXQvtC00LjQvCDRgSDRgdC10YDQstC10YDQvdC+0Lkg0YHRgtC+0YDQvtC90Ys6CiAgICAgICAgICAgIC0tINCyINC+0LTQuNC90L7Rh9C90L7QuSDQuNCz0YDQtSDRjdGC0L4g0YLQvtGCINC20LUg0L/RgNC+0YbQtdGB0YEsINC4IGdhbWUuQ29uc29sZUNvbW1hbmQg0YDQsNC30YDQtdGI0ZHQvS4KICAgICAgICAgICAgdGltZXIuU2ltcGxlKDIuNSwgZnVuY3Rpb24oKQogICAgICAgICAgICAgICAgcGNhbGwoZnVuY3Rpb24oKQogICAgICAgICAgICAgICAgICAgIGlmIGdhbWUgYW5kIGdhbWUuQ29uc29sZUNvbW1hbmQgdGhlbiBnYW1lLkNvbnNvbGVDb21tYW5kKCJxdWl0XG4iKSBlbmQKICAgICAgICAgICAgICAgIGVuZCkKICAgICAgICAgICAgZW5kKQogICAgICAgIGVuZAogICAgZW5kKQoKICAgIGhvb2suQWRkKCJTaHV0RG93biIsICJnbW9kX2Zwc19hdXRvdGVzdF9zZCIsIGZ1bmN0aW9uKCkKICAgICAgICBzdG9wVGltZXJzKCkKICAgICAgICBjbGVhbnVwUHJvcHMoKQogICAgZW5kKQoKZWxzZWlmIENMSUVOVCB0aGVuCiAgICBsb2NhbCBydW5JZCA9IG5pbAogICAgbG9jYWwgb2tSZWFkLCBjb250ZW50ID0gcGNhbGwoZnVuY3Rpb24oKSByZXR1cm4gZmlsZS5SZWFkKCJnbW9kX2Zwc19ydW4udHh0IikgZW5kKQogICAgaWYgb2tSZWFkIGFuZCB0eXBlKGNvbnRlbnQpID09ICJzdHJpbmciIHRoZW4KICAgICAgICBydW5JZCA9IGNvbnRlbnQ6Z3N1YigiJXMrIiwgIiIpCiAgICBlbmQKICAgIGlmIG5vdCBydW5JZCBvciBydW5JZCA9PSAiIiB0aGVuIHJldHVybiBlbmQKCiAgICBsb2NhbCBXQVJNVVBfU0VDID0gNAogICAgbG9jYWwgRU1QVFlfU0VDID0gMTIKICAgIGxvY2FsIFNFVFRMRV9TRUMgPSAyCiAgICBsb2NhbCBQUk9QU19TRUMgPSAxMgoKICAgIGlmIG5vdCBuZXQgdGhlbiByZXR1cm4gZW5kCiAgICBpZiBub3QgKG5ldC5SZWNlaXZlIG9yIG5ldC5TdGFydCkgdGhlbiByZXR1cm4gZW5kCgogICAgbG9jYWwgQ1ZBUlMgPSB7CiAgICAgICAgImdtb2RfbWNvcmVfdGVzdCIsICJtYXRfcXVldWVfbW9kZSIsCiAgICAgICAgImNsX3RocmVhZGVkX2JvbmVfc2V0dXAiLCAicl90aHJlYWRlZF9wYXJ0aWNsZXMiLAogICAgICAgICJyX3F1ZXVlZF9yb3BlcyIsICJzdHVkaW9fcXVldWVfbW9kZSIsCiAgICAgICAgImZwc19tYXgiLCAibWF0X3Bvd2Vyc2F2aW5nc21vZGUiLAogICAgICAgICJyX3Jvb3Rsb2QiLCAicl9sb2QiLCAibWF0X3BpY21pcCIsICJtYXRfcmVkdWNlZmlsbHJhdGUiLAogICAgICAgICJyX3NoYWRvd3MiLCAicl9zaGFkb3dyZW5kZXJ0b3RleHR1cmUiLCAicl9mbGFzaGxpZ2h0ZGVwdGh0ZXh0dXJlIiwKICAgICAgICAicl9zaGFkb3dtYXhyZW5kZXJlZCIsCiAgICAgICAgInJfV2F0ZXJEcmF3UmVmbGVjdGlvbiIsICJyX1dhdGVyRHJhd1JlZnJhY3Rpb24iLAogICAgICAgICJyX3dhdGVyZm9yY2VleHBlbnNpdmUiLCAicl93YXRlcmZvcmNlcmVmbGVjdGVudGl0aWVzIiwKICAgICAgICAibWF0X2hkcl9sZXZlbCIsICJtYXRfY29sb3Jjb3JyZWN0aW9uIiwgIm1hdF9zcGVjdWxhciIsICJtYXRfYnVtcG1hcCIsCiAgICAgICAgIm1hdF9hbnRpYWxpYXMiLCAibWF0X2FhcXVhbGl0eSIsICJtYXRfZm9yY2VhbmlzbyIsICJtYXRfdHJpbGluZWFyIiwKICAgICAgICAibWF0X3ZzeW5jIiwgIm1hdF9tb3Rpb25fYmx1cl9lbmFibGVkIiwKICAgICAgICAicl9kcmF3ZGV0YWlscHJvcHMiLCAibWF0X3JlZHVjZXBhcnRpY2xlcyIsICJyX2RyYXdmbGVja3MiLAogICAgICAgICJyX2R5bmFtaWMiLCAicl8zZHNreSIsICJyX2RyYXdtb2RlbGRlY2FscyIsICJyX2RlY2Fsc3RhdGljcHJvcHMiLAogICAgICAgICJtYXRfZHhsZXZlbCIsCiAgICB9CgogICAgbG9jYWwgc3RhdGUgPSAid2FpdCIKICAgIGxvY2FsIHN0YWdlU3RhcnQgPSAwCiAgICBsb2NhbCB3YWl0Q29vbGRvd24gPSAwCiAgICBsb2NhbCBxdWl0U2VudCA9IGZhbHNlCiAgICBsb2NhbCBzdGF0cyA9IHsKICAgICAgICBlbXB0eSA9IHsgbiA9IDAsIHN1bSA9IDAsIG1pbiA9IG1hdGguaHVnZSwgbWF4ID0gMCB9LAogICAgICAgIHByb3BzID0geyBuID0gMCwgc3VtID0gMCwgbWluID0gbWF0aC5odWdlLCBtYXggPSAwIH0sCiAgICB9CgogICAgbG9jYWwgZnVuY3Rpb24gc2FmZUNvblZhcihuYW1lKQogICAgICAgIGxvY2FsIHYgPSBHZXRDb25WYXIobmFtZSkKICAgICAgICBpZiBub3QgdiB0aGVuIHJldHVybiBuaWwgZW5kCiAgICAgICAgbG9jYWwgb2ssIHZhbCA9IHBjYWxsKGZ1bmN0aW9uKCkgcmV0dXJuIHY6R2V0U3RyaW5nKCkgZW5kKQogICAgICAgIGlmIG9rIGFuZCB2YWwgfj0gbmlsIHRoZW4gcmV0dXJuIHRvc3RyaW5nKHZhbCkgZW5kCiAgICAgICAgb2ssIHZhbCA9IHBjYWxsKGZ1bmN0aW9uKCkgcmV0dXJuIHRvc3RyaW5nKHY6R2V0RmxvYXQoKSkgZW5kKQogICAgICAgIGlmIG9rIGFuZCB2YWwgfj0gbmlsIHRoZW4gcmV0dXJuIHZhbCBlbmQKICAgICAgICByZXR1cm4gbmlsCiAgICBlbmQKCiAgICBsb2NhbCBmdW5jdGlvbiBzZW5kKG1zZykKICAgICAgICBuZXQuU3RhcnQoImdtb2RfZnBzX2F1dG90ZXN0IikKICAgICAgICBuZXQuV3JpdGVTdHJpbmcobXNnKQogICAgICAgIG5ldC5TZW5kVG9TZXJ2ZXIoKQogICAgZW5kCgogICAgbG9jYWwgZnVuY3Rpb24gc3RhZ2VGcHMocykKICAgICAgICBpZiBzLm4gPD0gMCB0aGVuIHJldHVybiAwLCAwLCAwIGVuZAogICAgICAgIGxvY2FsIGF2Z0R0ID0gcy5zdW0gLyBzLm4KICAgICAgICByZXR1cm4gMSAvIGF2Z0R0LCAxIC8gcy5tYXgsIDEgLyBzLm1pbgogICAgZW5kCgogICAgbG9jYWwgZnVuY3Rpb24gYnVpbGRSZXBvcnQoKQogICAgICAgIGxvY2FsIGxpbmVzID0ge30KICAgICAgICBsb2NhbCBmdW5jdGlvbiBhZGQoaywgdikKICAgICAgICAgICAgaWYgdiA9PSBuaWwgdGhlbiB2ID0gIm4vYSIgZW5kCiAgICAgICAgICAgIGxpbmVzWyNsaW5lcyArIDFdID0gdG9zdHJpbmcoaykgLi4gIj0iIC4uIHRvc3RyaW5nKHYpCiAgICAgICAgZW5kCiAgICAgICAgYWRkKCJyZXBvcnQiLCAiZ21vZF9mcHNfYXV0b3Rlc3QiKQogICAgICAgIGFkZCgicnVuIiwgcnVuSWQpCiAgICAgICAgYWRkKCJ0aW1lc3RhbXAiLCBvcy5kYXRlKCIlWS0lbS0lZCAlSDolTTolUyIpKQogICAgICAgIGFkZCgibWFwIiwgZ2FtZS5HZXRNYXAoKSkKICAgICAgICBhZGQoImdhbWVtb2RlIiwgZW5naW5lLkFjdGl2ZUdhbWVtb2RlKCkpCiAgICAgICAgYWRkKCJzaW5nbGVwbGF5ZXIiLCB0b3N0cmluZyhnYW1lLlNpbmdsZVBsYXllcigpKSkKICAgICAgICBhZGQoInNjcmVlbiIsIHRvc3RyaW5nKFNjclcoKSkgLi4gIngiIC4uIHRvc3RyaW5nKFNjckgoKSkpCiAgICAgICAgbG9jYWwgb2tEeCwgZHggPSBwY2FsbChmdW5jdGlvbigpIHJldHVybiByZW5kZXIuR2V0RFhMZXZlbCgpIGVuZCkKICAgICAgICBhZGQoImR4bGV2ZWwiLCBva0R4IGFuZCB0b3N0cmluZyhkeCkgb3IgIm4vYSIpCiAgICAgICAgYWRkKCJ3YXJtdXBfc2VjIiwgV0FSTVVQX1NFQykKICAgICAgICBhZGQoImVtcHR5X3NlYyIsIEVNUFRZX1NFQykKICAgICAgICBhZGQoInByb3BzX3NlYyIsIFBST1BTX1NFQykKCiAgICAgICAgbG9jYWwgZUF2ZywgZU1pbiwgZU1heCA9IHN0YWdlRnBzKHN0YXRzLmVtcHR5KQogICAgICAgIGFkZCgiZW1wdHlfc2FtcGxlcyIsIHN0YXRzLmVtcHR5Lm4pCiAgICAgICAgYWRkKCJlbXB0eV9mcHNfYXZnIiwgc3RyaW5nLmZvcm1hdCgiJS4yZiIsIGVBdmcpKQogICAgICAgIGFkZCgiZW1wdHlfZnBzX21pbiIsIHN0cmluZy5mb3JtYXQoIiUuMmYiLCBlTWluKSkKICAgICAgICBhZGQoImVtcHR5X2Zwc19tYXgiLCBzdHJpbmcuZm9ybWF0KCIlLjJmIiwgZU1heCkpCgogICAgICAgIGxvY2FsIHBBdmcsIHBNaW4sIHBNYXggPSBzdGFnZUZwcyhzdGF0cy5wcm9wcykKICAgICAgICBhZGQoInByb3BzX3NhbXBsZXMiLCBzdGF0cy5wcm9wcy5uKQogICAgICAgIGFkZCgicHJvcHNfZnBzX2F2ZyIsIHN0cmluZy5mb3JtYXQoIiUuMmYiLCBwQXZnKSkKICAgICAgICBhZGQoInByb3BzX2Zwc19taW4iLCBzdHJpbmcuZm9ybWF0KCIlLjJmIiwgcE1pbikpCiAgICAgICAgYWRkKCJwcm9wc19mcHNfbWF4Iiwgc3RyaW5nLmZvcm1hdCgiJS4yZiIsIHBNYXgpKQoKICAgICAgICBpZiBzdGF0cy5wcm9wcy5uID4gMCB0aGVuCiAgICAgICAgICAgIGFkZCgicHJvcHNfZnJhbWV0aW1lX2F2Z19tcyIsIHN0cmluZy5mb3JtYXQoIiUuM2YiLCAoc3RhdHMucHJvcHMuc3VtIC8gc3RhdHMucHJvcHMubikgKiAxMDAwKSkKICAgICAgICAgICAgYWRkKCJwcm9wc19mcmFtZXRpbWVfbWF4X21zIiwgc3RyaW5nLmZvcm1hdCgiJS4zZiIsIHN0YXRzLnByb3BzLm1heCAqIDEwMDApKQogICAgICAgIGVuZAoKICAgICAgICBmb3IgaSA9IDEsICNDVkFSUyBkbwogICAgICAgICAgICBhZGQoImN2YXJfIiAuLiBDVkFSU1tpXSwgc2FmZUNvblZhcihDVkFSU1tpXSkgb3IgInVuc2V0IikKICAgICAgICBlbmQKICAgICAgICBhZGQoInN0YXR1cyIsICJvayIpCiAgICAgICAgcmV0dXJuIHRhYmxlLmNvbmNhdChsaW5lcywgIlxuIikgLi4gIlxuIgogICAgZW5kCgogICAgbG9jYWwgZnVuY3Rpb24gd3JpdGVSZXBvcnQoKQogICAgICAgIGxvY2FsIG9rLCBlcnIgPSBwY2FsbChmdW5jdGlvbigpCiAgICAgICAgICAgIGZpbGUuV3JpdGUoImdtb2RfZnBzX2F1dG90ZXN0XyIgLi4gcnVuSWQgLi4gIi50eHQiLCBidWlsZFJlcG9ydCgpKQogICAgICAgIGVuZCkKICAgICAgICBpZiBub3Qgb2sgdGhlbgogICAgICAgICAgICBwcmludCgiW2dtb2RfZnBzX2F1dG90ZXN0XSB3cml0ZSBmYWlsZWQ6ICIgLi4gdG9zdHJpbmcoZXJyKSkKICAgICAgICBlbmQKICAgIGVuZAoKICAgIGxvY2FsIGZ1bmN0aW9uIGFkZFNhbXBsZShidWNrZXQsIGR0KQogICAgICAgIGlmIGR0IGFuZCBkdCA+IDAgYW5kIGR0IDwgMSB0aGVuCiAgICAgICAgICAgIGJ1Y2tldC5uID0gYnVja2V0Lm4gKyAxCiAgICAgICAgICAgIGJ1Y2tldC5zdW0gPSBidWNrZXQuc3VtICsgZHQKICAgICAgICAgICAgaWYgZHQgPCBidWNrZXQubWluIHRoZW4gYnVja2V0Lm1pbiA9IGR0IGVuZAogICAgICAgICAgICBpZiBkdCA+IGJ1Y2tldC5tYXggdGhlbiBidWNrZXQubWF4ID0gZHQgZW5kCiAgICAgICAgZW5kCiAgICBlbmQKCiAgICBsb2NhbCBmdW5jdGlvbiB0cnlTdGFydCgpCiAgICAgICAgaWYgc3RhdGUgfj0gIndhaXQiIHRoZW4gcmV0dXJuIGVuZAogICAgICAgIGxvY2FsIG9rLCBwbHkgPSBwY2FsbChMb2NhbFBsYXllcikKICAgICAgICBpZiBvayBhbmQgSXNWYWxpZChwbHkpIGFuZCBnYW1lLlNpbmdsZVBsYXllcigpIHRoZW4KICAgICAgICAgICAgc3RhdGUgPSAid2FybXVwIgogICAgICAgICAgICBzdGFnZVN0YXJ0ID0gUmVhbFRpbWUoKQogICAgICAgICAgICBzZW5kKCJzcGluIikKICAgICAgICAgICAgcHJpbnQoIltnbW9kX2Zwc19hdXRvdGVzdF0gcnVuICIgLi4gcnVuSWQgLi4gIjogd2FybXVwIikKICAgICAgICBlbmQKICAgIGVuZAoKICAgIGhvb2suQWRkKCJJbml0UG9zdEVudGl0eSIsICJnbW9kX2Zwc19hdXRvdGVzdF9pbml0IiwgZnVuY3Rpb24oKQogICAgICAgIHRyeVN0YXJ0KCkKICAgIGVuZCkKCiAgICBob29rLkFkZCgiVGhpbmsiLCAiZ21vZF9mcHNfYXV0b3Rlc3RfdGhpbmsiLCBmdW5jdGlvbigpCiAgICAgICAgaWYgc3RhdGUgPT0gIndhaXQiIHRoZW4KICAgICAgICAgICAgaWYgUmVhbFRpbWUoKSA+PSB3YWl0Q29vbGRvd24gdGhlbgogICAgICAgICAgICAgICAgd2FpdENvb2xkb3duID0gUmVhbFRpbWUoKSArIDEKICAgICAgICAgICAgICAgIHRyeVN0YXJ0KCkKICAgICAgICAgICAgZW5kCiAgICAgICAgICAgIHJldHVybgogICAgICAgIGVuZAoKICAgICAgICBpZiBzdGF0ZSA9PSAid2FybXVwIiB0aGVuCiAgICAgICAgICAgIGlmIChSZWFsVGltZSgpIC0gc3RhZ2VTdGFydCkgPj0gV0FSTVVQX1NFQyB0aGVuCiAgICAgICAgICAgICAgICBzdGF0ZSA9ICJlbXB0eSIKICAgICAgICAgICAgICAgIHN0YWdlU3RhcnQgPSBSZWFsVGltZSgpCiAgICAgICAgICAgIGVuZAogICAgICAgICAgICByZXR1cm4KICAgICAgICBlbmQKCiAgICAgICAgaWYgc3RhdGUgPT0gImVtcHR5IiB0aGVuCiAgICAgICAgICAgIGFkZFNhbXBsZShzdGF0cy5lbXB0eSwgUmVhbEZyYW1lVGltZSgpKQogICAgICAgICAgICBpZiAoUmVhbFRpbWUoKSAtIHN0YWdlU3RhcnQpID49IEVNUFRZX1NFQyB0aGVuCiAgICAgICAgICAgICAgICBzZW5kKCJzcGF3biIpCiAgICAgICAgICAgICAgICBzZW5kKCJ3YWxrIikKICAgICAgICAgICAgICAgIHN0YXRlID0gInNldHRsZSIKICAgICAgICAgICAgICAgIHN0YWdlU3RhcnQgPSBSZWFsVGltZSgpCiAgICAgICAgICAgIGVuZAogICAgICAgICAgICByZXR1cm4KICAgICAgICBlbmQKCiAgICAgICAgaWYgc3RhdGUgPT0gInNldHRsZSIgdGhlbgogICAgICAgICAgICBpZiAoUmVhbFRpbWUoKSAtIHN0YWdlU3RhcnQpID49IFNFVFRMRV9TRUMgdGhlbgogICAgICAgICAgICAgICAgc3RhdGUgPSAicHJvcHMiCiAgICAgICAgICAgICAgICBzdGFnZVN0YXJ0ID0gUmVhbFRpbWUoKQogICAgICAgICAgICBlbmQKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgZW5kCgogICAgICAgIGlmIHN0YXRlID09ICJwcm9wcyIgdGhlbgogICAgICAgICAgICBhZGRTYW1wbGUoc3RhdHMucHJvcHMsIFJlYWxGcmFtZVRpbWUoKSkKICAgICAgICAgICAgaWYgKFJlYWxUaW1lKCkgLSBzdGFnZVN0YXJ0KSA+PSBQUk9QU19TRUMgdGhlbgogICAgICAgICAgICAgICAgd3JpdGVSZXBvcnQoKQogICAgICAgICAgICAgICAgcHJpbnQoIltnbW9kX2Zwc19hdXRvdGVzdF0gcnVuICIgLi4gcnVuSWQgLi4gIjogcmVwb3J0IHdyaXR0ZW4iKQogICAgICAgICAgICAgICAgc2VuZCgiY2xlYW51cCIpCiAgICAgICAgICAgICAgICBzdGF0ZSA9ICJmaW5pc2hpbmciCiAgICAgICAgICAgICAgICBzdGFnZVN0YXJ0ID0gUmVhbFRpbWUoKQogICAgICAgICAgICBlbmQKICAgICAgICAgICAgcmV0dXJuCiAgICAgICAgZW5kCgogICAgICAgIGlmIHN0YXRlID09ICJmaW5pc2hpbmciIHRoZW4KICAgICAgICAgICAgLS0g0JLRi9GF0L7QtCDQtNC10LvQsNC10YIg0YHQtdGA0LLQtdGA0L3QsNGPINGH0LDRgdGC0YwgKGdhbWUuQ29uc29sZUNvbW1hbmQoInF1aXQiKSkuCiAgICAgICAgICAgIC0tINCa0LvQuNC10L3RgtGB0LrQuNC5IFJ1bkNvbnNvbGVDb21tYW5kKCJxdWl0Iikg0LfQsNCx0LvQvtC60LjRgNC+0LLQsNC9INC00LLQuNC20LrQvtC8LgogICAgICAgICAgICAtLSDQldGB0LvQuCDRh9C10YDQtdC3IDE1INGB0LXQutGD0L3QtCDQuNCz0YDQsCDQstGB0ZEg0LXRidGRINC+0YLQutGA0YvRgtCwIOKAlCDQv9GA0L7QsdGD0LXQvCDQsdC10LfQvtC/0LDRgdC90YvQtQogICAgICAgICAgICAtLSDQstCw0YDQuNCw0L3RgtGLICjRgtC+0LvRjNC60L4g0LIg0L7QtNC40L3QvtGH0L3QvtC5INC40LPRgNC1KSwg0LjQvdCw0YfQtSDQv9GA0L7RgdGC0L4g0LbQtNGR0LwsINC/0L7QutCwCiAgICAgICAgICAgIC0tIGdtb2QtYXV0by5jbWQg0LfQsNC60YDQvtC10YIg0L/RgNC+0YbQtdGB0YEg0YHQsNC8LgogICAgICAgICAgICBpZiBub3QgcXVpdFNlbnQgYW5kIChSZWFsVGltZSgpIC0gc3RhZ2VTdGFydCkgPj0gMTUgdGhlbgogICAgICAgICAgICAgICAgcXVpdFNlbnQgPSB0cnVlCiAgICAgICAgICAgICAgICBwY2FsbChmdW5jdGlvbigpCiAgICAgICAgICAgICAgICAgICAgaWYgZ2FtZSBhbmQgZ2FtZS5TaW5nbGVQbGF5ZXIgYW5kIGdhbWUuU2luZ2xlUGxheWVyKCkgYW5kIGdhbWUuQ29uc29sZUNvbW1hbmQgdGhlbgogICAgICAgICAgICAgICAgICAgICAgICBnYW1lLkNvbnNvbGVDb21tYW5kKCJxdWl0XG4iKQogICAgICAgICAgICAgICAgICAgIGVuZAogICAgICAgICAgICAgICAgZW5kKQogICAgICAgICAgICBlbmQKICAgICAgICBlbmQKICAgIGVuZCkKZW5kCg=='
$HighB64 = 'Ly8gPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PQovLyAgR2FycnkncyBNb2Qg4oCUINC/0YDQvtGE0LjQu9GMIMKr0JLRi9GB0L7QutCw0Y8g0LPRgNCw0YTQuNC60LAgKyDQvNCw0LrRgdC40LzQsNC70YzQvdGL0Lkg0YHRgtCw0LHQuNC70YzQvdGL0LkgRlBTwrsKLy8gINCd0LDRgdGC0YDQvtC10L0g0L/QvtC0INGC0LLQvtC5INCf0Jo6IFBlbnRpdW0gRzIwMjAgKDIg0Y/QtNGA0LApLCBSYWRlb24gSEQgNDgwMCAoMSDQk9CRKSwKLy8gIDQg0JPQkSDQntCX0KMsIDEzNjB4MTAyNCBAIDYwINCT0YYsIEdNb2QgeDY0IChtYWluKSwg0L/QsNC/0LrQsCBmOlxzdGVhbVwuLi5cR2FycnlzTW9kCi8vCi8vICDQpNCw0LnQuzogZ2FycnlzbW9kXGNmZ1xhdXRvZXhlYy5jZmcKLy8gINCf0YDQuNC80LXQvdC10L3QuNC1OiBnbW9kLWZwcy1hcHBseS5jbWQgICAo0LjQu9C4IC9oaWdoKQovLyAg0K3RgtC+INC/0YDQvtGE0LjQu9GMIOKEljEg0LTQu9GPIEEvQi3RgtC10YHRgtCwOiDRj9Cy0L3QsNGPINC80L3QvtCz0L7Qv9C+0YLQvtGH0L3QvtGB0YLRjCArINCy0YHRkSDQutCw0YfQtdGB0YLQstC+IEhpZ2guCi8vCi8vICDQn9Cg0JjQndCm0JjQnyAo0L/QviDRgtCy0L7QtdC80YMg0L/QvtC00YLQstC10YDQttC00ZHQvdC90L7QvNGDINC90LDQsdC70Y7QtNC10L3QuNGOKTog0L3QsCDRgtCy0L7RkdC8INCf0Jog0LLRi9GB0L7QutC40LUKLy8gINC90LDRgdGC0YDQvtC50LrQuCDQs9GA0LDRhNC40LrQuCDQtNCw0Y7RgiDQkdCe0JvQrNCo0JUgRlBTLCDRh9C10Lwg0L3QuNC30LrQuNC1LiDQn9C+0Y3RgtC+0LzRgyDQvdC4INC+0LTQvdCwINGB0YLRgNC+0LrQsAovLyAg0L3QuNC20LUg0L3QtSDQv9C+0L3QuNC20LDQtdGCINC60LDRh9C10YHRgtCy0L46INC90LDQvtCx0L7RgNC+0YIsINCy0YHRkSwg0YfRgtC+INGDINGC0LXQsdGPINGB0LXQudGH0LDRgSDRgdGC0L7QuNGCINC90LjQt9C60L4KLy8gICjQstC+0LTQsCwgSERSLCDRgdC/0LXQutGD0LvRj9GALCDQsdCw0LzQvywg0YHQs9C70LDQttC40LLQsNC90LjQtSwg0YTQuNC70YzRgtGA0LDRhtC40Y8sIHJfbG9kKSwg0L/QvtC00L3Rj9GC0L4KLy8gINC00L4gSGlnaCwg0LAg0LjQtyDRgdC70YPQttC10LHQvdGL0YUg0LrQvtC80LDQvdC0INC+0YHRgtCw0LLQu9C10L3RiyDRgtC+0LvRjNC60L4g0YHRg9GJ0LXRgdGC0LLRg9GO0YnQuNC1INCyINGC0LLQvtC10LkKLy8gINGB0LHQvtGA0LrQtSBHTW9kICjQv9GA0L7QstC10YDQtdC90L4g0YLQstC+0LjQvCDRgtC10YHRgtC+0LwgMjAyNi0xMi0xNCkuCi8vCi8vICDQp9GC0L4g0YPQsdGA0LDQvdC+INC40Lcg0YHRgtCw0YDRi9GFINC60L7QvdGE0LjQs9C+0LIg0Lgg0L/QvtGH0LXQvNGDOgovLyAgICogY2xfdGhyZWFkZWRfY2xpZW50X2xlYWZfc3lzdGVtLCByX3RocmVhZGVkX2NsaWVudF9zaGFkb3dfbWFuYWdlciwKLy8gICAgIHJfdGhyZWFkZWRfcmVuZGVyYWJsZXMg4oCUINCyINGC0LLQvtC10LkgeDY0LdGB0LHQvtGA0LrQtSDRjdGC0L4gwqtVbmtub3duIGNvbW1hbmTCuzsKLy8gICAqIGVuZ2luZV9ub19mb2N1c19zbGVlcCwgcl9tYXhkbGlnaHRzIOKAlCDQsiDRgtCy0L7QtdC5INGB0LHQvtGA0LrQtSDQuNGFINC90LXRgiAodW5zZXQpLgovLyA9PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09CgovLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KLy8gMS4g0JzQvdC+0LPQvtC/0L7RgtC+0YfQvdC+0YHRgtGMICgyINGP0LTRgNCwIENQVSkg4oCUINGB0YPRidC10YHRgtCy0YPRjtGJ0LjQtSDQutC+0L3QstCw0YDRiyDRgtCy0L7QtdC5INGB0LHQvtGA0LrQuAovLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KLy8gZ21vZF9tY29yZV90ZXN0OiDQsdGL0LvQviAtMSAo0LDQstGC0L4pIC0+IDEgKNC/0YDQuNC90YPQtNC40YLQtdC70YzQvdC+INCy0LrQu9GO0YfQtdC90L4pLgpnbW9kX21jb3JlX3Rlc3QgMQovLyBtYXRfcXVldWVfbW9kZTog0LHRi9C70L4gLTEgKNCw0LLRgtC+KSAtPiAyICjQvNC90L7Qs9C+0L/QvtGC0L7Rh9C90LDRjyDQvtGH0LXRgNC10LTRjCDQvNCw0YLQtdGA0LjQsNC70L7QsikuCi8vICAg0JXRgdC70Lgg0L/QvtGP0LLRj9GC0YHRjyDRhNGA0LjQt9GLL9Cy0YvQu9C10YLRiyDigJQg0L/RgNC40LzQtdC90LggZ21vZC1mcHMtYXBwbHkuY21kIC9oaWdoYXV0bwovLyAgICjRgtCw0Lwg0YLQviDQttC1INC60LDRh9C10YHRgtCy0L4sINC90L4g0L/QvtGC0L7QutC4INCyINCw0LLRgtC+LdGA0LXQttC40LzQtSkuCm1hdF9xdWV1ZV9tb2RlIDIKY2xfdGhyZWFkZWRfYm9uZV9zZXR1cCAxCnJfdGhyZWFkZWRfcGFydGljbGVzIDEKcl9xdWV1ZWRfcm9wZXMgMQpzdHVkaW9fcXVldWVfbW9kZSAxCm1hdF9wb3dlcnNhdmluZ3Ntb2RlIDAKCi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQovLyAyLiDQm9C40LzQuNGCINC60LDQtNGA0L7QsgovLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KLy8gZnBzX21heDog0LHRi9C70L4gMTAwMC4gMCA9INCx0LXQtyDQu9C40LzQuNGC0LAg0LTQstC40LbQutCwICjRgyDRgtC10LHRjyDRgdGA0LXQtNC90LjQuSAyOTQsINC/0LjQuiA0NzUpLgovLyAgINCU0LvRjyDQv9GA0L7QstC10YDQutC4INGB0YLQsNCx0LjQu9GM0L3QvtGB0YLQuCDQtdGB0YLRjCDQv9GA0L7RhNC40LvRjCAvaGlnaGNhcCAoZnBzX21heCAxMjApLgpmcHNfbWF4IDAKCi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQovLyAzLiDQmtCw0YfQtdGB0YLQstC+IOKAlCDQktCr0KHQntCa0J7QlSAo0L3QtSDQv9C+0L3QuNC20LDQtdC8LCDQsCDQv9C+0LTQvdC40LzQsNC10Lwg0YLQviwg0YfRgtC+INCx0YvQu9C+INC30LDQvdC40LbQtdC90L4pCi8vIC0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLQovLyDQnNC+0LTQtdC70Lg6INCx0YvQu9C+IHJfbG9kIDIgKNC90LjQt9C60LDRjyDQtNC10YLQsNC70LjQt9Cw0YbQuNGPKSAtPiAtMSAo0L/QviDRgNCw0YHRgdGC0L7Rj9C90LjRjiwg0LrQsNC6INC30LDQtNGD0LzQsNC90L4pLAovLyByX3Jvb3Rsb2QgMCAoSGlnaCkg0L7RgdGC0LDQstC70Y/QtdC8LgpyX3Jvb3Rsb2QgMApyX2xvZCAtMQovLyDQotC10LrRgdGC0YPRgNGLOiDQsdGL0LvQviBtYXRfcGljbWlwIDAgKEhpZ2gpIC0+IC0xIChWZXJ5IEhpZ2gpLgptYXRfcGljbWlwIC0xCi8vINCo0LXQudC00LXRgNGLOiBtYXRfcmVkdWNlZmlsbHJhdGUgMCAoSGlnaCkg4oCUINGD0LbQtSDRhdC+0YDQvtGI0L4uCm1hdF9yZWR1Y2VmaWxscmF0ZSAwCi8vINCi0LXQvdC4OiDQsdGL0LvQviBIaWdoLCDQvdC+IHJfc2hhZG93bWF4cmVuZGVyZWQgMCAtPiAxMSAo0L/QvtC70L3QvtGG0LXQvdC90YvQtSDRgtC10L3QuCkuCnJfc2hhZG93cyAxCnJfc2hhZG93cmVuZGVydG90ZXh0dXJlIDEKcl9mbGFzaGxpZ2h0ZGVwdGh0ZXh0dXJlIDEKcl9zaGFkb3dtYXhyZW5kZXJlZCAxMQovLyDQktC+0LTQsDog0LHRi9C70L4gU2ltcGxlICjQvtGC0YDQsNC20LXQvdC40Y8gMCkgLT4gUmVmbGVjdCBBbGwuCnJfV2F0ZXJEcmF3UmVmbGVjdGlvbiAxCnJfV2F0ZXJEcmF3UmVmcmFjdGlvbiAxCnJfd2F0ZXJmb3JjZWV4cGVuc2l2ZSAxCnJfd2F0ZXJmb3JjZXJlZmxlY3RlbnRpdGllcyAxCi8vIEhEUjog0LHRi9C70L4gMCAoTm9uZSkgLT4gMiAoRnVsbCkuINCV0YHQu9C4INC60LDQutCw0Y8t0YLQviDRgdGC0LDRgNCw0Y8g0LrQsNGA0YLQsCDRgSBIRFIKLy8g0LHRg9C00LXRgiDQstGL0LPQu9GP0LTQtdGC0Ywg0YHRgtGA0LDQvdC90L4g4oCUINCy0LXRgNC90LggMCDQstGA0YPRh9C90YPRjiDQsiDQutC+0L3RgdC+0LvQuCDQuNC70Lgg0YHQutCw0LbQuCDQvNC90LUuCm1hdF9oZHJfbGV2ZWwgMgovLyDQptCy0LXRgtC+0LrQvtGA0YDQtdC60YbQuNGPOiDRg9C20LUgMSwg0L7RgdGC0LDQstC70Y/QtdC8LgptYXRfY29sb3Jjb3JyZWN0aW9uIDEKLy8g0KHQv9C10LrRg9C70Y/RgCDQuCDQsdCw0LzQvzog0LHRi9C70L4gMCAtPiAxLgptYXRfc3BlY3VsYXIgMQptYXRfYnVtcG1hcCAxCi8vINCh0LPQu9Cw0LbQuNCy0LDQvdC40LUg0Lgg0YTQuNC70YzRgtGA0LDRhtC40Y86INCx0YvQu9C+IDAvMCAtPiA0eCBNU0FBICsgMTZ4INCw0L3QuNC30L7RgtGA0L7Qv9C40Y8uCm1hdF9hbnRpYWxpYXMgNAptYXRfYWFxdWFsaXR5IDAKbWF0X2ZvcmNlYW5pc28gMTYKbWF0X3RyaWxpbmVhciAwCi8vINCU0LXRgtCw0LvQuDog0LHRi9C70L4gZmxlY2tzIDAsIG1vZGVsZGVjYWxzIDAsIDNkc2t5IDAgLT4g0LLQvtC30LLRgNCw0YnQsNC10Lwg0YHRgtCw0L3QtNCw0YDRgiBIaWdoLgpyX2RyYXdkZXRhaWxwcm9wcyAxCm1hdF9yZWR1Y2VwYXJ0aWNsZXMgMApyX2RyYXdmbGVja3MgMQpyX2RyYXdtb2RlbGRlY2FscyAxCnJfM2Rza3kgMQpyX2R5bmFtaWMgMQovLyBNb3Rpb24gYmx1ciDQuCBWLVN5bmMg4oCUINCy0YvQutC70Y7Rh9C10L3RiyAo0Y3RgtC+INC90LUg0L/RgNC+INC60LDRh9C10YHRgtCy0L4sINCwINC/0YDQviDQvtGC0LfRi9Cy0YfQuNCy0L7RgdGC0YwpLgptYXRfbW90aW9uX2JsdXJfZW5hYmxlZCAwCm1hdF92c3luYyAwCgovLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KLy8gNC4g0JTQuNCw0LPQvdC+0YHRgtC40LrQsCDQuCDRgdC+0YXRgNCw0L3QtdC90LjQtQovLyAtLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0tLS0KLy8gY2xfc2hvd2ZwcyAxIOKAlCDRgdGH0ZHRgtGH0LjQuiBGUFMgKNC00LvRjyDQt9Cw0LzQtdGA0L7Qsjsg0LzQvtC20L3QviAwINC/0L7RgdC70LUg0YLQtdGB0YLQsCkuCmNsX3Nob3dmcHMgMQovLyBob3N0X3dyaXRlY29uZmlnINGB0L7RhdGA0LDQvdGP0LXRgiDQt9C90LDRh9C10L3QuNGPINCyIGNvbmZpZy5jZmcuINCU0L7Qu9C20L3QsCDQsdGL0YLRjCDQn9Ce0KHQm9CV0JTQndCV0JkuCmhvc3Rfd3JpdGVjb25maWcK'
$HighAutoB64 = 'Ly8gPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PQovLyAgR2FycnkncyBNb2Qg4oCUINC/0YDQvtGE0LjQu9GMIMKr0JLRi9GB0L7QutCw0Y8g0LPRgNCw0YTQuNC60LAgKyDQkNCS0KLQni3Qv9C+0YLQvtC60LjCuyAo0LLQsNGA0LjQsNC90YIgQiDRgtC10YHRgtCwKQovLyAg0KLQviDQttC1INC60LDRh9C10YHRgtCy0L4gSGlnaCwg0YfRgtC+INCyIGF1dG9leGVjX2hpZ2guY2ZnLCDQvdC+INC80L3QvtCz0L7Qv9C+0YLQvtGH0L3QvtGB0YLRjCDQvtGB0YLQsNCy0LvQtdC90LAKLy8gINCyINCw0LLRgtC+LdGA0LXQttC40LzQtSwg0LrQsNC6INCx0YvQu9C+INGDINGC0LXQsdGPINC00L4g0Y3QutGB0L/QtdGA0LjQvNC10L3RgtCwOgovLyAgICBnbW9kX21jb3JlX3Rlc3QgLTEsIG1hdF9xdWV1ZV9tb2RlIC0xLCBjbF90aHJlYWRlZF9ib25lX3NldHVwIDAuCi8vICDQndGD0LbQtdC9LCDRh9GC0L7QsdGLINGH0LXRgdGC0L3QviDRgdGA0LDQstC90LjRgtGMINC90LAg0L7QtNC90L7QuSDQutCw0YDRgtC1OiDCq9GP0LLQvdGL0LUg0L/QvtGC0L7QutC4wrsg0L/RgNC+0YLQuNCyIMKr0LDQstGC0L7Cuy4KLy8gINCf0YDQuNC80LXQvdC10L3QuNC1OiBnbW9kLWZwcy1hcHBseS5jbWQgL2hpZ2hhdXRvCi8vID09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT0KCmdtb2RfbWNvcmVfdGVzdCAtMQptYXRfcXVldWVfbW9kZSAtMQpjbF90aHJlYWRlZF9ib25lX3NldHVwIDAKcl90aHJlYWRlZF9wYXJ0aWNsZXMgMQpyX3F1ZXVlZF9yb3BlcyAxCnN0dWRpb19xdWV1ZV9tb2RlIDEKbWF0X3Bvd2Vyc2F2aW5nc21vZGUgMAoKZnBzX21heCAwCgpyX3Jvb3Rsb2QgMApyX2xvZCAtMQptYXRfcGljbWlwIC0xCm1hdF9yZWR1Y2VmaWxscmF0ZSAwCnJfc2hhZG93cyAxCnJfc2hhZG93cmVuZGVydG90ZXh0dXJlIDEKcl9mbGFzaGxpZ2h0ZGVwdGh0ZXh0dXJlIDEKcl9zaGFkb3dtYXhyZW5kZXJlZCAxMQpyX1dhdGVyRHJhd1JlZmxlY3Rpb24gMQpyX1dhdGVyRHJhd1JlZnJhY3Rpb24gMQpyX3dhdGVyZm9yY2VleHBlbnNpdmUgMQpyX3dhdGVyZm9yY2VyZWZsZWN0ZW50aXRpZXMgMQptYXRfaGRyX2xldmVsIDIKbWF0X2NvbG9yY29ycmVjdGlvbiAxCm1hdF9zcGVjdWxhciAxCm1hdF9idW1wbWFwIDEKbWF0X2FudGlhbGlhcyA0Cm1hdF9hYXF1YWxpdHkgMAptYXRfZm9yY2VhbmlzbyAxNgptYXRfdHJpbGluZWFyIDAKcl9kcmF3ZGV0YWlscHJvcHMgMQptYXRfcmVkdWNlcGFydGljbGVzIDAKcl9kcmF3ZmxlY2tzIDEKcl9kcmF3bW9kZWxkZWNhbHMgMQpyXzNkc2t5IDEKcl9keW5hbWljIDEKbWF0X21vdGlvbl9ibHVyX2VuYWJsZWQgMAptYXRfdnN5bmMgMAoKY2xfc2hvd2ZwcyAxCmhvc3Rfd3JpdGVjb25maWcK'
$HighCapB64 = 'Ly8gPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PQovLyAgR2FycnkncyBNb2Qg4oCUINC/0YDQvtGE0LjQu9GMIMKr0JLRi9GB0L7QutCw0Y8g0LPRgNCw0YTQuNC60LAgKyDQu9C40LzQuNGCIDEyMCBGUFPCuyAo0LLQsNGA0LjQsNC90YIgQyDRgtC10YHRgtCwKQovLyAg0KLQviDQttC1LCDRh9GC0L4gYXV0b2V4ZWNfaGlnaC5jZmcsINC90L4gZnBzX21heCAxMjAg0LLQvNC10YHRgtC+IDAuCi8vICDQl9Cw0YfQtdC8OiDQvNC+0L3QuNGC0L7RgCA2MCDQk9GGLCDRgyDRgtC10LHRjyDRgdGA0LXQtNC90LjQuSBGUFMgfjI5NCDQuCDQv9GA0L7RgdCw0LTQutC4INC00L4gfjI0LgovLyAg0J7Qs9GA0LDQvdC40YfQtdC90LjQtSDQutCw0LTRgNC+0LIg0L3QtSDQv9C+0LLRi9GI0LDQtdGCINGB0YDQtdC00L3QuNC5IEZQUywg0L3QviDQvNC+0LbQtdGCINGD0LHRgNCw0YLRjCDRgdC60LDRh9C60LgKLy8gINGE0YDQtdC50LzRgtCw0LnQvNCwICjRgNC+0LLQvdC10LUg0LrQsNGA0YLQuNC90LrQsCwg0LzQtdC90YzRiNC1INC90LDQs9GA0LXQstCwINGB0YLQsNGA0L7QuSBIRCA0ODAwINC4IEcyMDIwKS4KLy8gINCf0YDQuNC80LXQvdC10L3QuNC1OiBnbW9kLWZwcy1hcHBseS5jbWQgL2hpZ2hjYXAKLy8gPT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PT09PQoKZ21vZF9tY29yZV90ZXN0IDEKbWF0X3F1ZXVlX21vZGUgMgpjbF90aHJlYWRlZF9ib25lX3NldHVwIDEKcl90aHJlYWRlZF9wYXJ0aWNsZXMgMQpyX3F1ZXVlZF9yb3BlcyAxCnN0dWRpb19xdWV1ZV9tb2RlIDEKbWF0X3Bvd2Vyc2F2aW5nc21vZGUgMAoKZnBzX21heCAxMjAKCnJfcm9vdGxvZCAwCnJfbG9kIC0xCm1hdF9waWNtaXAgLTEKbWF0X3JlZHVjZWZpbGxyYXRlIDAKcl9zaGFkb3dzIDEKcl9zaGFkb3dyZW5kZXJ0b3RleHR1cmUgMQpyX2ZsYXNobGlnaHRkZXB0aHRleHR1cmUgMQpyX3NoYWRvd21heHJlbmRlcmVkIDExCnJfV2F0ZXJEcmF3UmVmbGVjdGlvbiAxCnJfV2F0ZXJEcmF3UmVmcmFjdGlvbiAxCnJfd2F0ZXJmb3JjZWV4cGVuc2l2ZSAxCnJfd2F0ZXJmb3JjZXJlZmxlY3RlbnRpdGllcyAxCm1hdF9oZHJfbGV2ZWwgMgptYXRfY29sb3Jjb3JyZWN0aW9uIDEKbWF0X3NwZWN1bGFyIDEKbWF0X2J1bXBtYXAgMQptYXRfYW50aWFsaWFzIDQKbWF0X2FhcXVhbGl0eSAwCm1hdF9mb3JjZWFuaXNvIDE2Cm1hdF90cmlsaW5lYXIgMApyX2RyYXdkZXRhaWxwcm9wcyAxCm1hdF9yZWR1Y2VwYXJ0aWNsZXMgMApyX2RyYXdmbGVja3MgMQpyX2RyYXdtb2RlbGRlY2FscyAxCnJfM2Rza3kgMQpyX2R5bmFtaWMgMQptYXRfbW90aW9uX2JsdXJfZW5hYmxlZCAwCm1hdF92c3luYyAwCgpjbF9zaG93ZnBzIDEKaG9zdF93cml0ZWNvbmZpZwo='

$BackupRoot = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'GMod-FPS-Backups'
if (-not $BackupRoot -or $BackupRoot -eq 'GMod-FPS-Backups') {
    $BackupRoot = Join-Path $env:USERPROFILE 'Documents\GMod-FPS-Backups'
}
$SettingsFile = Join-Path $env:APPDATA 'gmod-fps\settings.ini'
$OrigDir = Join-Path $env:APPDATA 'gmod-fps\before'

function Save-Setting([string]$path, [string]$gmodPath) {
    try {
        $dir = Split-Path -Parent $path
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        Set-Content -LiteralPath $path -Value $gmodPath -Encoding UTF8
    } catch { }
}

function Get-SteamRoot {
    $p = $null
    try {
        $reg = Get-ItemProperty -Path 'HKCU:\Software\Valve\Steam' -Name 'SteamPath' -ErrorAction Stop
        if ($reg.SteamPath) { $p = ($reg.SteamPath -replace '/', '\') }
    } catch { }
    if (-not $p -or -not (Test-Path $p)) {
        $cands = @()
        if (${env:ProgramFiles(x86)}) { $cands += (Join-Path ${env:ProgramFiles(x86)} 'Steam') }
        if ($env:ProgramFiles) { $cands += (Join-Path $env:ProgramFiles 'Steam') }
        $cands += 'C:\Steam'
        $cands += 'D:\Steam'
        foreach ($c in $cands) {
            if ($c -and (Test-Path (Join-Path $c 'steam.exe'))) { $p = $c; break }
        }
        if (-not $p) {
            foreach ($c in $cands) { if ($c -and (Test-Path $c)) { $p = $c; break } }
        }
    }
    return $p
}

function Find-GmodRoot {
    $override = $env:GMOD_FPS_PATH
    if ($override -and (Test-Path (Join-Path $override 'garrysmod\cfg'))) { return $override }
    if (Test-Path $SettingsFile) {
        try {
            $sv = (Get-Content -LiteralPath $SettingsFile -Raw -ErrorAction Stop).Trim()
            if ($sv -and (Test-Path (Join-Path $sv 'garrysmod\cfg'))) { return $sv }
        } catch { }
    }
    $libs = New-Object System.Collections.Generic.List[string]
    $steamRoot = Get-SteamRoot
    if ($steamRoot -and -not $libs.Contains($steamRoot)) { [void]$libs.Add($steamRoot) }
    foreach ($c in @('C:\SteamLibrary','D:\SteamLibrary','E:\SteamLibrary','C:\Steam','D:\Steam')) {
        if ((Test-Path $c) -and -not $libs.Contains($c)) { [void]$libs.Add($c) }
    }
    $snapshot = @($libs)
    foreach ($lib in $snapshot) {
        $vdf = Join-Path $lib 'steamapps\libraryfolders.vdf'
        if (Test-Path $vdf) {
            try {
                $text = Get-Content -LiteralPath $vdf -Raw -ErrorAction Stop
                if ($text) {
                    foreach ($m in [regex]::Matches($text, '"path"\s+"([^"]+)"')) {
                        $pp = $m.Groups[1].Value -replace '\\\\', '\'
                        if ((Test-Path $pp) -and -not $libs.Contains($pp)) { [void]$libs.Add($pp) }
                    }
                }
            } catch { }
        }
    }
    foreach ($lib in $libs) {
        foreach ($nm in @('GarrysMod', "Garry's Mod")) {
            $gp = Join-Path $lib ("steamapps\common\" + $nm)
            if (Test-Path (Join-Path $gp 'garrysmod\cfg')) {
                Save-Setting $SettingsFile $gp
                return $gp
            }
        }
    }
    return $null
}

function Get-GmodProcesses {
    return @(Get-Process -Name 'gmod','hl2' -ErrorAction SilentlyContinue)
}

function Stop-Gmod {
    $procs = Get-GmodProcesses
    foreach ($pr in $procs) {
        try { $pr | Stop-Process -Force -ErrorAction SilentlyContinue } catch { }
    }
    if ($procs.Count -gt 0) { Start-Sleep -Seconds 2 }
}

function Ensure-OrigSnapshot([string]$GmodPath) {
    if (Test-Path (Join-Path $OrigDir 'manifest.txt')) { return }
    New-Item -ItemType Directory -Path $OrigDir -Force | Out-Null
    $cfgDir = Join-Path $GmodPath 'garrysmod\cfg'
    $autoexec = Join-Path $cfgDir 'autoexec.cfg'
    $config = Join-Path $cfgDir 'config.cfg'
    if (Test-Path $autoexec) {
        Copy-Item -LiteralPath $autoexec -Destination (Join-Path $OrigDir 'autoexec.cfg') -Force
        Set-Content -LiteralPath (Join-Path $OrigDir 'manifest.txt') -Value 'autoexec_existed=1' -Encoding ASCII
    } else {
        Set-Content -LiteralPath (Join-Path $OrigDir 'manifest.txt') -Value 'autoexec_existed=0' -Encoding ASCII
    }
    if (Test-Path $config) {
        Copy-Item -LiteralPath $config -Destination (Join-Path $OrigDir 'config.cfg') -Force
    }
}

function New-Backup([string]$GmodPath) {
    $cfgDir = Join-Path $GmodPath 'garrysmod\cfg'
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $dest = Join-Path $BackupRoot ('auto-' + $stamp)
    $n = 2
    while (Test-Path $dest) {
        $dest = Join-Path $BackupRoot ('auto-' + $stamp + '-' + $n)
        $n++
    }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    foreach ($f in @('autoexec.cfg','config.cfg')) {
        $src = Join-Path $cfgDir $f
        if (Test-Path $src) { Copy-Item -LiteralPath $src -Destination (Join-Path $dest $f) -Force }
    }
    return $dest
}

function Write-Autoexec([string]$GmodPath, [string]$Text) {
    $autoexec = Join-Path $GmodPath 'garrysmod\cfg\autoexec.cfg'
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($autoexec, $Text, $utf8NoBom)
}

function Restore-Orig([string]$GmodPath) {
    $cfgDir = Join-Path $GmodPath 'garrysmod\cfg'
    $autoexec = Join-Path $cfgDir 'autoexec.cfg'
    $config = Join-Path $cfgDir 'config.cfg'
    $manifest = Join-Path $OrigDir 'manifest.txt'
    $existed = $true
    if (Test-Path $manifest) {
        $line = Get-Content -LiteralPath $manifest -Raw
        if ($line -match 'autoexec_existed=0') { $existed = $false }
    }
    if ($existed -and (Test-Path (Join-Path $OrigDir 'autoexec.cfg'))) {
        Copy-Item -LiteralPath (Join-Path $OrigDir 'autoexec.cfg') -Destination $autoexec -Force
    } elseif (-not $existed -and (Test-Path $autoexec)) {
        Remove-Item -LiteralPath $autoexec -Force
    }
    if (Test-Path (Join-Path $OrigDir 'config.cfg')) {
        Copy-Item -LiteralPath (Join-Path $OrigDir 'config.cfg') -Destination $config -Force
    }
}

function Get-ProfileText([string]$key) {
    if ($key -eq 'high')     { return [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($HighB64)) }
    if ($key -eq 'highauto') { return [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($HighAutoB64)) }
    if ($key -eq 'highcap')  { return [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($HighCapB64)) }
    return $null
}

function Parse-Report([string]$path) {
    $h = @{}
    if (-not (Test-Path $path)) { return $h }
    foreach ($line in (Get-Content -LiteralPath $path -ErrorAction SilentlyContinue)) {
        $idx = $line.IndexOf('=')
        if ($idx -gt 0) {
            $k = $line.Substring(0, $idx).Trim()
            $v = $line.Substring($idx + 1).Trim()
            $h[$k] = $v
        }
    }
    return $h
}

function Invoke-Run([string]$GmodPath, [string]$SteamExe, [string]$RunId, [string]$ProfileKey, [string]$Label) {
    Write-Host ''
    Write-Host ('=== Запуск ' + $RunId + ': ' + $Label + ' ===') -ForegroundColor Cyan

    if ($ProfileKey -eq 'orig') {
        Restore-Orig $GmodPath
    } else {
        $txt = Get-ProfileText $ProfileKey
        if ($null -eq $txt) { throw ('Нет профиля: ' + $ProfileKey) }
        Write-Autoexec $GmodPath $txt
    }

    $dataDir = Join-Path $GmodPath 'garrysmod\data'
    if (-not (Test-Path $dataDir)) { New-Item -ItemType Directory -Path $dataDir -Force | Out-Null }
    [System.IO.File]::WriteAllText((Join-Path $dataDir 'gmod_fps_run.txt'), $RunId, (New-Object System.Text.UTF8Encoding($false)))

    $report = Join-Path $dataDir ('gmod_fps_autotest_' + $RunId + '.txt')
    if (Test-Path $report) { Remove-Item -LiteralPath $report -Force -ErrorAction SilentlyContinue }
    $oldConsole = Join-Path $GmodPath 'garrysmod\console.log'
    if (Test-Path $oldConsole) { Remove-Item -LiteralPath $oldConsole -Force -ErrorAction SilentlyContinue }

    Stop-Gmod
    Start-Process -FilePath $SteamExe -ArgumentList '-applaunch 4000 -console -condebug +map gm_construct' | Out-Null

    $deadline = (Get-Date).AddSeconds(150)
    $got = $false
    while ((Get-Date) -lt $deadline) {
        if (Test-Path $report) {
            Start-Sleep -Milliseconds 500
            $h = Parse-Report $report
            if ($h.ContainsKey('status') -and $h['status'] -eq 'ok') { $got = $true; break }
        }
        Start-Sleep -Milliseconds 700
    }

    # дождаться выхода игры (серверный Lua сам вызывает quit), иначе закрыть принудительно
    $exitDeadline = (Get-Date).AddSeconds(25)
    while ((Get-Date) -lt $exitDeadline) {
        if ((Get-GmodProcesses).Count -eq 0) { break }
        Start-Sleep -Milliseconds 700
    }
    Stop-Gmod

    if (-not $got) {
        Write-Host ('  ! Отчёт ' + $RunId + ' не появился (игра не загрузила карту?).') -ForegroundColor Red
        return $null
    }
    $h2 = Parse-Report $report
    Write-Host ('  OK: пустая карта avg=' + $h2['empty_fps_avg'] + ' FPS (мин ' + $h2['empty_fps_min'] + '), с пропами avg=' + $h2['props_fps_avg'] + ' FPS (мин ' + $h2['props_fps_min'] + ', макс фрейм ' + $h2['props_frametime_max_ms'] + ' мс)') -ForegroundColor Green
    return $h2
}

try {
    $GmodPath = Find-GmodRoot
    if (-not $GmodPath) {
        Write-Host "Garry's Mod не найден автоматически." -ForegroundColor Red
        Write-Host 'Задай путь: set GMOD_FPS_PATH=D:\SteamLibrary\steamapps\common\GarrysMod и запусти снова.'
        exit 2
    }
    $steamRoot = Get-SteamRoot
    $steamExe = $null
    if ($steamRoot) { $steamExe = Join-Path $steamRoot 'steam.exe' }
    if (-not $steamExe -or -not (Test-Path $steamExe)) {
        throw 'Не найден steam.exe. Запусти игру через Steam вручную — автоматический прогон невозможен.'
    }

    Write-Host ("Garry's Mod: " + $GmodPath) -ForegroundColor Cyan
    Write-Host 'Это займёт примерно 3-6 минут: 4 запуска игры (по ~30-50 сек каждый).'
    Write-Host 'Игра сама зайдёт в локальную gm_construct, покрутится, поставит 30 пропов и выйдет.'

    Ensure-OrigSnapshot $GmodPath
    $backup = New-Backup $GmodPath
    Write-Host ('Бэкап исходных настроек: ' + $backup)

    # положить lua-автотест
    $luaDir = Join-Path $GmodPath 'garrysmod\lua\autorun'
    if (-not (Test-Path $luaDir)) { New-Item -ItemType Directory -Path $luaDir -Force | Out-Null }
    $luaPath = Join-Path $luaDir 'zz_gmod_fps_autotest.lua'
    $luaBytes = [Convert]::FromBase64String($LuaB64)
    [System.IO.File]::WriteAllBytes($luaPath, $luaBytes)

    # отключить конфликтующий старый бенчмарк, если остался
    $oldBench = Join-Path $GmodPath 'garrysmod\lua\autorun\client\zz_gmod_fps_benchmark.lua'
    if (Test-Path $oldBench) { Remove-Item -LiteralPath $oldBench -Force -ErrorAction SilentlyContinue }

    $results = [ordered]@{}
    $results['orig']     = Invoke-Run $GmodPath $steamExe 'orig'     'orig'     'как сейчас (твои настройки)'
    $results['high']     = Invoke-Run $GmodPath $steamExe 'high'     'high'     'High-качество + потоки вкл., fps_max 0'
    $results['highauto'] = Invoke-Run $GmodPath $steamExe 'highauto' 'highauto' 'High-качество + потоки авто'
    $results['highcap']  = Invoke-Run $GmodPath $steamExe 'highcap'  'highcap'  'High-качество + fps_max 120'

    # убрать lua и служебный файл, вернуть исходные настройки
    if (Test-Path $luaPath) { Remove-Item -LiteralPath $luaPath -Force -ErrorAction SilentlyContinue }
    $runTxt = Join-Path $GmodPath 'garrysmod\data\gmod_fps_run.txt'
    if (Test-Path $runTxt) { Remove-Item -LiteralPath $runTxt -Force -ErrorAction SilentlyContinue }
    Restore-Orig $GmodPath

    # собрать сводку
    $labels = @{
        orig     = 'КАК СЕЙЧАС (исходные настройки)'
        high     = 'A: High + потоки вкл., fps_max 0'
        highauto = 'B: High + потоки авто'
        highcap  = 'C: High + fps_max 120'
    }
    $order = @('orig','high','highauto','highcap')
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('===== GARRY''S MOD: АВТО-ТЕСТ ПРОФИЛЕЙ (gm_construct) =====')
    $lines.Add('Собрано: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
    $lines.Add(('Путь: ' + $GmodPath))
    $lines.Add('')
    $lines.Add('Профиль                               | пустая карта avg/min FPS | с 30 пропами avg/min/max FPS | макс фрейм мс')
    $lines.Add('--------------------------------------+--------------------------+------------------------------+-------------')
    foreach ($k in $order) {
        $h = $results[$k]
        if ($null -eq $h) {
            $lines.Add(($labels[$k].PadRight(37) + ' | (нет данных)'))
            continue
        }
        $name = $labels[$k].PadRight(37)
        $e = ($h['empty_fps_avg'] + ' / ' + $h['empty_fps_min']).PadRight(24)
        $p = ($h['props_fps_avg'] + ' / ' + $h['props_fps_min'] + ' / ' + $h['props_fps_max']).PadRight(28)
        $ft = $h['props_frametime_max_ms']
        $lines.Add(($name + ' | ' + $e + ' | ' + $p + ' | ' + $ft))
    }
    $lines.Add('')
    $lines.Add('--- Значения конваров по каждому прогону ---')
    foreach ($k in $order) {
        $h = $results[$k]
        if ($null -eq $h) { continue }
        $lines.Add('')
        $lines.Add('[' + $k + ']')
        foreach ($ck in @('gmod_mcore_test','mat_queue_mode','cl_threaded_bone_setup','fps_max','r_rootlod','r_lod','mat_picmip','mat_hdr_level','mat_specular','mat_bumpmap','mat_antialias','mat_forceaniso','r_WaterDrawReflection','r_shadows','r_shadowmaxrendered','r_3dsky','r_drawflecks','r_drawmodeldecals','mat_colorcorrection')) {
            $key = 'cvar_' + $ck
            if ($h.ContainsKey($key)) { $lines.Add('  ' + $ck + '=' + $h[$key]) }
        }
    }
    $lines.Add('')
    $lines.Add('Исходные настройки восстановлены. Бэкап: ' + $backup)
    $summary = ($lines -join "`r`n")

    $desk = [Environment]::GetFolderPath('Desktop')
    $outFile = Join-Path $desk ('gmod_autotest_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.txt')
    [System.IO.File]::WriteAllText($outFile, $summary, (New-Object System.Text.UTF8Encoding($false)))

    Write-Host ''
    Write-Host $summary
    Write-Host ''
    Write-Host ('Сохранено: ' + $outFile) -ForegroundColor Green
    try {
        Set-Clipboard -Value $summary
        Write-Host 'Сводка скопирована в буфер обмена — вставь в чат.' -ForegroundColor Green
    } catch {
        try { $summary | clip.exe } catch { }
    }
}
catch {
    Write-Host ''
    Write-Host ('Ошибка: ' + $_.Exception.Message) -ForegroundColor Red
    # попытаться вернуть исходники и убрать временный lua
    try {
        $gp = Find-GmodRoot
        if ($gp) {
            $lp = Join-Path $gp 'garrysmod\lua\autorun\zz_gmod_fps_autotest.lua'
            if (Test-Path $lp) { Remove-Item -LiteralPath $lp -Force -ErrorAction SilentlyContinue }
            $rt = Join-Path $gp 'garrysmod\data\gmod_fps_run.txt'
            if (Test-Path $rt) { Remove-Item -LiteralPath $rt -Force -ErrorAction SilentlyContinue }
            Restore-Orig $gp
        }
    } catch { }
    exit 1
}
exit 0
