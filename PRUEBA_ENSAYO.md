# Prueba del push de EliteTrack en el ensayo del VPS

Solo ensayo (`~/traccar-ensayo-sutran`, `debug-ensayo.xml`, puerto web 8083, OsmAnd 15055).
**No tocar** `/opt/traccar/traccar.xml`, el puerto `5055` ni `systemctl restart traccar`.

La app apunta a `app.elitetrack.site` (producción) y el ensayo solo escucha en 127.0.0.1, así
que el celular no puede iniciar sesión en el ensayo. Por eso el token del celular se copia a
mano al usuario del ensayo (paso 5).

## 1. Descargar la cuenta de servicio (en tu PC)

Consola de Firebase → proyecto **elitetrack-app** → ⚙ Configuración del proyecto →
**Cuentas de servicio** → **Generar nueva clave privada**. Se descarga un JSON en Descargas.
Es una credencial: no la subas a git ni la mandes por chat.

## 2. Copiarla al VPS (PowerShell en tu PC)

```powershell
scp "$HOME\Downloads\elitetrack-app-firebase-adminsdk-*.json" elitetrack@64.227.27.188:~/firebase-elitetrack.json
```

## 3. Activar firebase en `debug-ensayo.xml` (en el VPS)

```bash
ssh elitetrack@64.227.27.188
chmod 600 ~/firebase-elitetrack.json
cd ~/traccar-ensayo-sutran
cp debug-ensayo.xml debug-ensayo.xml.antes-firebase
python3 - <<'PY'
import json, re
ruta = 'debug-ensayo.xml'
xml = open(ruta, encoding='utf-8').read()
cuenta = json.dumps(json.load(open('/home/elitetrack/firebase-elitetrack.json')))
m = re.search(r"<entry key=['\"]notificator\.types['\"]>([^<]*)</entry>", xml)
if m:
    tipos = [t.strip() for t in m.group(1).split(',') if t.strip()]
    if 'firebase' not in tipos:
        tipos.append('firebase')
    xml = xml[:m.start(1)] + ','.join(tipos) + xml[m.end(1):]
else:
    xml = xml.replace('</properties>', "    <entry key='notificator.types'>web,mail,command,firebase</entry>\n</properties>")
xml = re.sub(r"\s*<entry key=['\"]notificator\.firebase\.(serviceAccount|androidChannel|sound)['\"]>.*?</entry>", '', xml, flags=re.S)
xml = xml.replace('</properties>',
    "    <entry key='notificator.firebase.serviceAccount'><![CDATA[" + cuenta + "]]></entry>\n"
    "    <entry key='notificator.firebase.androidChannel'>alertas_elitetrack</entry>\n"
    "    <entry key='notificator.firebase.sound'>alerta_elitetrack</entry>\n"
    "</properties>")
open(ruta, 'w', encoding='utf-8').write(xml)
print('OK')
PY
grep -n "notificator\.\(types\|firebase.androidChannel\|firebase.sound\)" debug-ensayo.xml
```

Si el ensayo todavía corre un JAR sin el PR #28, las claves `androidChannel` y `sound` se
ignoran sin error: igual suena el sonido de la empresa, porque la app usa
`alertas_elitetrack` como canal por defecto.

## 4. Reiniciar SOLO el ensayo (en el VPS)

```bash
cd ~/traccar-ensayo-sutran && mkdir -p logs && pkill -f "tracker-server.jar debug-ensayo.xml"; while pgrep -f "debug-ensayo.xml" >/dev/null; do sleep 1; done; nohup java -jar target/tracker-server.jar debug-ensayo.xml > logs/ensayo.out.log 2>&1 & echo $! > /tmp/elitetrack-map-test.pid; sleep 25; curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8083/; pgrep -af "debug-ensayo.xml"
```

Debe responder `200` y mostrar un solo proceso java.

## 5. Celular: instalar la app y copiar el token

1. Instala `EliteTrack-1.0.0-etapa1.apk`, inicia sesión y permite notificaciones.
2. Cuenta → **Copiar token de notificaciones**. Pásalo a tu PC (por ejemplo, WhatsApp a ti mismo).

## 6. Poner el token en el usuario del ensayo y activar firebase en la notificación (en el VPS)

```bash
cd ~/traccar-ensayo-sutran
read -r -p "Token del celular: " TOKEN
read -r -s -p "Contraseña de admin@elitetrack.site en el ensayo: " PASSWORD; echo
JAR=$(mktemp)
curl -sS -f -c "$JAR" --data-urlencode "email=admin@elitetrack.site" --data-urlencode "password=$PASSWORD" http://127.0.0.1:8083/api/session >/dev/null
USUARIO=$(curl -sS -f -b "$JAR" http://127.0.0.1:8083/api/session)
curl -sS -f -b "$JAR" -X PUT -H "Content-Type: application/json" \
  -d "$(jq --arg t "$TOKEN" '.attributes.notificationTokens = $t' <<<"$USUARIO")" \
  "http://127.0.0.1:8083/api/users/$(jq -r .id <<<"$USUARIO")" | jq -r '.attributes.notificationTokens'
rm -f "$JAR"
BASE_URL=http://127.0.0.1:8083 EMAIL=admin@elitetrack.site PASSWORD="$PASSWORD" NOTIFICATOR=firebase ./tools/replicar_notificaciones.sh
unset PASSWORD
```

La notificación del ensayo no debe tener también el canal `traccar` (borraría el token).

## 7. Disparar "Jammer Detectado" (en el VPS, puerto 15055)

```bash
U="http://127.0.0.1:15055/?id=865124073074769&lat=-12.05&lon=-77.04"
curl -s "$U&out1=false"; sleep 3
curl -s "$U&out1=true"
```

Debe llegar "📡 Jammer Detectado" con el sonido de la empresa. Tocarlo abre la ubicación
(esa pantalla consulta producción, así que el evento del ensayo no se verá ahí; es esperado).

Si no llega: `grep -i firebase ~/traccar-ensayo-sutran/logs/ensayo.out.log | tail`.

## Volver atrás

```bash
cd ~/traccar-ensayo-sutran && cp debug-ensayo.xml.antes-firebase debug-ensayo.xml
```

Después, reiniciar el ensayo con el comando del paso 4.
