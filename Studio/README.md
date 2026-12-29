# 3D-показ вправ

Відео й кадри в `App/Moves` створено цією студією: `rig.js` згинає модель, `muscles.js` фарбує м'язи, `gear.js` будує тренажери, `moves.js` описує рух кожної вправи, `export.html` записує MP4 і WebP.

Модель тіла: MakeHuman (CC0), коміт a8bc2d54ff0ac92e78ff71431b1023eda42bf482. Файли `base.obj`, `default.mhskel`, `default_weights.mhw` і три `.target` треба покласти в окрему теку й передати її в `server.ps1 -data`.

Запуск: `server.ps1 -root . -data <тека моделі> -out <тека результату>`, далі відкрийте в Chrome `http://localhost:8791/export.html?p=0&of=1` і дочекайтеся файлу `export0.done` у теці результату. `check.html` перевіряє, що всі відео відтворюються.
