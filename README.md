# Náutica Libre — tu app de navegación con cartas y AIS

Prototipo de app para **Android e iOS** hecho con Flutter (un mismo código para los dos).

## Qué hace

- **Carta náutica** en pantalla con tu posición GPS, velocidad y rumbo.
- **Descarga automática de cartas**: baja sola unas 10 millas alrededor del barco
  y las vuelve a bajar cuando te mueves. Lo que miras en el mapa también se queda
  guardado. Las cartas se **actualizan solas** cuando tienen más de 30 días
  (lo puedes cambiar en Ajustes).
- **Botón de descarga** para bajarte una zona entera antes de salir (mejor con Wi-Fi).
- **Funciona sin cobertura** con lo descargado.
- **AIS** por tres vías: receptor a bordo por Wi-Fi (TCP o UDP) y por internet (AISHub).
- **Alarma de colisión**: calcula el CPA/TCPA de cada barco y avisa con vibración y sonido.

## De dónde salen las cartas (España / Mediterráneo)

Las cartas electrónicas oficiales del Instituto Hidrográfico de la Marina son de
pago y vienen cifradas (formato S-63), así que ninguna app puede bajarlas gratis.
Esta versión usa fuentes públicas:

| Capa | Fuente | Qué aporta |
|---|---|---|
| Mapa base | EMODnet (Comisión Europea) | Costa y relieve del fondo |
| Profundidades en color | EMODnet Bathymetry | Profundidad referida a la bajamar (LAT) |
| Balizamiento | OpenSeaMap | Faros, boyas, balizas y puertos |

Para añadir más fuentes basta con editar `lib/charts/tile_sources.dart`.

> ⚠️ Es una **ayuda** a la navegación. No sustituye a las cartas oficiales ni a los
> equipos obligatorios.

---

## Guía paso a paso (sin experiencia previa)

### Opción A: conseguir el APK de Android sin instalar nada (recomendada para empezar)

1. Crea una cuenta gratis en **github.com**.
2. Pulsa **New repository**, ponle un nombre (por ejemplo `nautica-libre`) y créalo.
3. En el repositorio, pulsa **uploading an existing file** y arrastra **todo el
   contenido** de esta carpeta (incluida la carpeta oculta `.github`).
   Si la carpeta `.github` no se ve, actívalo en tu ordenador:
   en Mac, `Cmd + Shift + .`; en Windows, Explorador → Vista → Elementos ocultos.
   Si aun así no se sube, pulsa **Add file → Create new file**, escribe como nombre
   `.github/workflows/build.yml` y pega el contenido de ese archivo.
4. Ve a la pestaña **Actions**. Verás "Compilar APK" en marcha (tarda unos 10 min).
5. Cuando salga en verde, entra y descarga **nautica-libre-apk**. Dentro está `app-release.apk`.
6. Pásalo al móvil Android, ábrelo y acepta "instalar apps de origen desconocido".

### Opción B: instalar Flutter en tu ordenador (para modificar la app)

1. Instala Flutter siguiendo la guía oficial: https://docs.flutter.dev/get-started/install
   (elige tu sistema y "Android"; en Mac también puedes elegir "iOS").
2. Instala **Android Studio** (lo pide la guía) y, si quieres, VS Code con la extensión Flutter.
3. Abre una terminal **dentro de esta carpeta** y ejecuta una línea cada vez:

   ```
   flutter create --platforms=android,ios --org com.nauticalibre --project-name nautica_libre .
   dart run tool/configurar_permisos.dart
   flutter pub get
   flutter test
   ```

   (Ojo con el punto final de la primera línea.)
4. Conecta tu móvil Android por cable con la **depuración USB** activada
   (Ajustes → Acerca del teléfono → pulsa 7 veces "Número de compilación" →
   Opciones de desarrollador → Depuración USB).
5. Ejecuta `flutter run`. La app se instala y se abre en el móvil.

### iPhone

Para iPhone hace falta un **Mac con Xcode**. Con los pasos de la opción B, abre
`ios/Runner.xcworkspace` en Xcode, elige tu Apple ID en *Signing & Capabilities*
y pulsa ▶ con el iPhone conectado. Con un Apple ID gratuito la app caduca a los 7 días;
para publicarla en la App Store necesitas la cuenta de desarrollador (99 $/año).
Publicar en Google Play cuesta 25 $ en un único pago.

---

## Configurar el AIS

**Receptor a bordo:** conecta el móvil a la Wi-Fi del receptor. En la app, Ajustes →
"Recibir por TCP" y pon la IP y el puerto de su manual. Muchos equipos usan
`192.168.1.1` y el puerto `2000`; el puerto NMEA estándar es `10110`. Si tu equipo
emite por UDP, activa "Recibir por UDP".

**Por internet:** la app usa AISHub, que da la clave gratis a quien comparte su
propio receptor AIS. Si no tienes receptor, la alternativa son los servicios de pago
(MarineTraffic, VesselFinder, Datalastic…). Se pueden añadir en `lib/ais/ais_manager.dart`.

## Estructura del código

```
lib/
  main.dart                  arranque de la app
  settings.dart              ajustes guardados
  ais/ais_decoder.dart       decodifica mensajes AIS (tipos 1,2,3,5,18,19,24)
  ais/ais_manager.dart       conexión TCP/UDP/AISHub, lista de barcos, alarmas
  ais/cpa.dart               cálculo de CPA/TCPA
  charts/tile_sources.dart   fuentes de cartas
  charts/offline_tiles.dart  caché sin conexión y descargas automáticas
  gps/gps_service.dart       GPS del teléfono
  screens/                   pantallas: mapa, lista AIS, ajustes
tool/configurar_permisos.dart  añade los permisos de Android/iOS
.github/workflows/build.yml    compila el APK en GitHub
```

## Próximos pasos posibles

- Rutas y waypoints, con exportación a GPX.
- Grabar la traza y llevar un cuaderno de bitácora.
- Alarma de fondeo.
- Leer GPS, viento y profundidad de la electrónica del barco por NMEA.
- Cartas oficiales S-63 con licencia de un distribuidor (de pago).
- Seguir el GPS con la pantalla apagada (modo segundo plano).
