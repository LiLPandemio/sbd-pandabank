# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio), Adria Vidosa (Aty)            |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |              adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Generador de datos sinteticos de PandaBank. Todo sale de Faker, aqui no
# hay ni un dato real. Lo lanza solo el servicio "seed" del compose, o a mano:
#   docker compose run --rm seed python generar_datos.py            -> si ya hay datos no hace nada
#   docker compose run --rm seed python generar_datos.py --force    -> OJITO: borra todo y regenera
# M2: entra con su propia cuenta (pandabank_carga, rol_carga) y SOLO desde 127.0.0.1, o sea desde el
# contenedor seed, que comparte red con el de la BD. Lanzarlo con python desde el host ya no vale

import os
import sys
import time
import random
import hashlib
import secrets
import unicodedata
from datetime import date, datetime, timedelta
from decimal import Decimal

import mysql.connector
from faker import Faker
from dotenv import load_dotenv

load_dotenv()                                           #Lee el .env de la raiz

DEBUG_MODE = True                                       #OFF EN PRODUCCION

#Seed settings
config = {}
config["semilla"]         = 2026                        #Misma semilla = mismos datos siempre
config["locale"]          = "es_ES"
config["n_clientes"]      = 300
config["n_transferencias"] = 600
config["n_prestamos"]     = 80
config["n_sesiones"]      = 450                         #Sesiones en el log de auditoria (ultimo mes)
config["entidad"]         = "9026"                      #Codigo de entidad de PandaBank (inventado)
config["bin"]             = "402026"                    #BIN de las tarjetas (inventado)
config["inicio_movs"]     = date(2025, 10, 1)           #Migracion al sistema nuevo, antes no hay movimientos
config["fecha_fin"]       = date(2026, 10, 12)          #Los datos llegan hasta aqui
config["demo_password"]   = os.getenv("DEMO_PASSWORD")  #Pass de los 4 usuarios demo, sale del .env

#Database configuration
database = {}
database["host"]          = os.getenv("DB_HOST", "127.0.0.1")
database["port"]          = int(os.getenv("DB_PORT", os.getenv("MYSQL_PORT", "3306")))  # MYSQL_PORT del .env
#database["user"]         = os.getenv("MYSQL_USER")     #ADIOS en M2, la cuenta de la app ya no puede escribir en las tablas
database["user"]          = os.getenv("DB_USER", "pandabank_carga")   #NUNCA root, ni la de la app
database["password"]      = os.getenv("DB_PASSWORD", os.getenv("MYSQL_CARGA_PASSWORD"))
database["database"]      = os.getenv("MYSQL_DATABASE", "pandabank")

fake = Faker(config["locale"])
Faker.seed(config["semilla"])
random.seed(config["semilla"])

CIUDADES_SUCURSALES = ["Barcelona", "Madrid", "Valencia", "Sevilla", "Bilbao", "Zaragoza", "Malaga", "Girona"]


def conectar(intentos=10):
    #Reintenta por si mysql todavia esta arrancando (ver healthcheck del compose)
    for i in range(1, intentos + 1):
        try:
            cnx = mysql.connector.connect(**database)
            return cnx
        except mysql.connector.Error as e:
            print(f"[SEED] Intento {i}/{intentos} sin conexion: {e}")
            time.sleep(3)
    print("[SEED] NO_DB_CONNECTION")
    return None


def sin_tildes(txt):
    #Para usuarios y correos, "Begoña Gómez" -> "begona.gomez"
    txt = unicodedata.normalize("NFKD", txt).encode("ascii", "ignore").decode("ascii")
    return txt.lower().replace(" ", "")


def calcular_dc(entidad, oficina, num_cuenta):
    #Digitos de control del CCC de toda la vida, pesos 1,2,4,8,5,10,9,7,3,6
    pesos = [1, 2, 4, 8, 5, 10, 9, 7, 3, 6]

    def digito(cifras):
        resto = 11 - sum(int(c) * p for c, p in zip(cifras, pesos)) % 11
        return 0 if resto == 11 else 1 if resto == 10 else resto

    return f"{digito('00' + entidad + oficina)}{digito(num_cuenta)}"


IBANS_USADOS = set()


def generar_iban(oficina):
    #ES + 2 digitos IBAN + entidad + oficina + DC + 10 digitos de cuenta
    while True:
        num_cuenta = f"{random.randint(0, 9999999999):010d}"
        ccc = config["entidad"] + oficina + calcular_dc(config["entidad"], oficina, num_cuenta) + num_cuenta
        resto = int(ccc + "142800") % 97                #"ES00" al final, E=14 S=28
        iban = f"ES{98 - resto:02d}{ccc}"
        if iban not in IBANS_USADOS:
            IBANS_USADOS.add(iban)
            return iban


def digito_luhn(num):
    total = 0
    for i, c in enumerate(reversed(num)):
        d = int(c)
        if i % 2 == 0:                                  #Desde la derecha se doblan las posiciones pares
            d *= 2
            if d > 9:
                d -= 9
        total += d
    return (10 - total % 10) % 10


def generar_pan():
    #BIN de PandaBank + 9 digitos + digito Luhn = 16
    base = config["bin"] + "".join(str(random.randint(0, 9)) for _ in range(9))
    return base + str(digito_luhn(base))


def fecha_entre(desde, hasta):
    dias = (hasta - desde).days
    return desde + timedelta(days=random.randint(0, max(dias, 0)))


#-------------------------------------------------------------------------
# GENERADORES
#-------------------------------------------------------------------------
def gen_sucursales():
    drows = []
    for i, ciudad in enumerate(CIUDADES_SUCURSALES, start=1):
        codigo = f"{i:02d}{random.randint(10, 99)}"     #4 digitos, ej 0137
        drows.append((i, codigo, f"PandaBank {ciudad} Centro", fake.street_address(), ciudad, fake.phone_number()))
    return drows


def gen_empleados(sucursales):
    drows = []
    plantilla = [("director", 1), ("gestor", 3), ("cajero", 2)]
    salarios = {"director": (3800, 5200), "gestor": (2300, 3200), "cajero": (1600, 2000),
                "auditor": (2800, 3600), "sistemas": (2700, 3900)}
    id_emp = 1
    for suc in sucursales:
        for puesto, cuantos in plantilla:
            for _ in range(cuantos):
                drows.append(nuevo_empleado(id_emp, suc[0], puesto, salarios))
                id_emp += 1
    #Servicios centrales, sin sucursal
    for puesto, cuantos in [("auditor", 2), ("sistemas", 3)]:
        for _ in range(cuantos):
            drows.append(nuevo_empleado(id_emp, None, puesto, salarios))
            id_emp += 1
    return drows


def nuevo_empleado(id_emp, id_suc, puesto, salarios):
    nombre = fake.first_name()
    apellidos = f"{fake.last_name()} {fake.last_name()}"
    correo = f"{sin_tildes(nombre)}.{sin_tildes(apellidos.split()[0])}{id_emp}@pandabank.example"
    salario = round(random.uniform(*salarios[puesto]), 2)
    return (id_emp, id_suc, fake.unique.nif(), nombre, apellidos, correo, fake.phone_number(),
            puesto, salario, fecha_entre(date(2008, 1, 1), date(2026, 6, 30)))


def gen_clientes(empleados):
    drows = []
    gestores = [e[0] for e in empleados if e[7] == "gestor"]
    for i in range(1, config["n_clientes"] + 1):
        nacimiento = fake.date_of_birth(minimum_age=18, maximum_age=90)
        alta = fecha_entre(date(2010, 1, 1), date(2026, 6, 30))
        drows.append((i, fake.unique.nif(), fake.first_name(), f"{fake.last_name()} {fake.last_name()}",
                      nacimiento, fake.unique.email(), fake.phone_number(), fake.street_address(),
                      fake.city(), fake.postcode(), random.choice(gestores), alta))
    return drows


def gen_cuentas(clientes, sucursales):
    #El saldo ya NO se inventa aqui, sale de simular_movimientos()
    drows = []
    id_cta = 1
    oficinas = {suc[0]: suc[1] for suc in sucursales}
    for cli in clientes:
        n = random.choices([1, 2, 3], weights=[70, 25, 5])[0]
        for _ in range(n):
            tipo = random.choices(["corriente", "nomina", "ahorro"], weights=[50, 35, 15])[0]
            apertura = fecha_entre(cli[11], config["fecha_fin"] - timedelta(days=20))
            estado = random.choices(["activa", "bloqueada"], weights=[97, 3])[0]
            #saldo = round(random.uniform(0, 25000), 2)     #ADIOS, no cuadraba con nada
            id_suc = random.choice(sucursales)[0]
            #iban = fake.iban()                         #ADIOS, salian IBAN de 400 bancos distintos
            iban = generar_iban(oficinas[id_suc])
            drows.append([id_cta, iban, cli[0], id_suc, tipo, 0, apertura, estado])
            id_cta += 1
    return drows


def gen_tarjetas(cuentas):
    drows = []
    id_tar = 1
    for cta in cuentas:
        if cta[4] == "ahorro":
            continue                                    #Las de ahorro no llevan tarjeta
        for _ in range(random.choices([0, 1, 2], weights=[20, 60, 20])[0]):
            caducidad = fin_de_mes(fecha_entre(date(2025, 11, 1), date(2030, 12, 31)))
            if caducidad < config["fecha_fin"]:
                estado = "caducada"
            else:
                estado = random.choices(["activa", "bloqueada"], weights=[95, 5])[0]
            drows.append((id_tar, cta[0], generar_pan(),
                          random.choice(["debito", "credito"]), caducidad, random.choice([300, 600, 1000]), estado))
            id_tar += 1
    return drows


def fin_de_mes(f):
    siguiente = date(f.year + (f.month // 12), f.month % 12 + 1, 1)
    return siguiente - timedelta(days=1)


def hora_random(f, desde=7, hasta=22):
    return datetime(f.year, f.month, f.day, random.randint(desde, hasta), random.randint(0, 59), random.randint(0, 59))


CONCEPTOS = {
    "ingreso":                ["Ingreso en efectivo", "Ingreso cheque", "Bizum recibido"],
    "reintegro":              ["Reintegro cajero", "Reintegro ventanilla"],
    "pago_tarjeta":           ["Mercadona", "Amazon", "Gasolinera Repsol", "Zara", "Restaurante", "Farmacia", "Spotify", "Renfe"],
    "recibo":                 ["Recibo luz", "Recibo agua", "Recibo movil", "Recibo gimnasio", "Seguro hogar"],
    "nomina":                 ["Nomina"],
    "comision":               ["Comision mantenimiento"],
}
IMPORTES = {                                            #En CENTIMOS, (min, max)
    "ingreso":                (2000, 60000),
    "reintegro":              (2000, 30000),
    "pago_tarjeta":           (300, 18000),
    "recibo":                 (1500, 15000),
    "comision":               (200, 1500),
}
CONCEPTOS_TRANSF = ["Alquiler", "Pago piso", "Cena", "Regalo", "Devolucion", "Factura", "Viaje", "Clases", "Varios"]


def gen_eventos(cuentas, tarjetas):
    #Genera todo lo que le pasa a cada cuenta SIN aplicar saldos todavia.
    #Evento = (fecha, orden, id_cuenta, tipo, importe_centimos, concepto, id_tarjeta, id_transferencia)
    eventos = []
    tarjetas_cta = {}
    for t in tarjetas:
        tarjetas_cta.setdefault(t[1], []).append(t)

    for cta in cuentas:
        id_cta, tipo_cta, apertura = cta[0], cta[4], cta[6]
        inicio = max(apertura, config["inicio_movs"])
        if apertura < config["inicio_movs"]:
            #Cuenta de antes de la migracion, entra con el saldo que tenia en el sistema viejo
            tope = 3000000 if tipo_cta == "ahorro" else 800000
            eventos.append((datetime(inicio.year, inicio.month, inicio.day, 0, 5), 0, id_cta, "ingreso",
                            random.randint(10000, tope), "Saldo migrado sistema anterior", None, None))
        else:
            eventos.append((hora_random(inicio, 9, 14), 0, id_cta, "ingreso",
                            random.randint(5000, 300000), "Ingreso apertura de cuenta", None, None))

        meses = max(1, (config["fecha_fin"] - inicio).days // 30)
        if tipo_cta == "ahorro":
            n = random.randint(1, 4)
            tipos = ["ingreso"] * 3 + ["reintegro"]
        else:
            n = int(meses * random.uniform(1.0, 2.5))
            tipos = ["pago_tarjeta"] * 4 + ["recibo"] * 3 + ["reintegro"] * 2 + ["ingreso"] * 2 + ["comision"]

        for _ in range(n):
            tipo = random.choice(tipos)
            f = hora_random(fecha_entre(inicio, config["fecha_fin"]))
            id_tar = None
            if tipo == "pago_tarjeta":
                validas = [t for t in tarjetas_cta.get(id_cta, []) if t[6] != "bloqueada" and t[4] >= f.date()]
                if not validas:
                    tipo = "recibo"                     #Sin tarjeta buena no hay pago con tarjeta
                else:
                    id_tar = random.choice(validas)[0]
            importe = random.randint(*IMPORTES[tipo])
            if tipo != "ingreso":
                importe = -importe
            eventos.append((f, 0, id_cta, tipo, importe, random.choice(CONCEPTOS[tipo]), id_tar, None))

        if tipo_cta == "nomina":
            sueldo = random.randint(110000, 320000)    #Cada cuenta cobra siempre lo mismo
            empresa = fake.company()
            vivienda = random.choice(["Recibo alquiler", "Recibo hipoteca"])
            cuota = int(sueldo * random.uniform(0.30, 0.50))
            f = date(inicio.year, inicio.month, 28)
            while f <= config["fecha_fin"]:
                if f >= inicio:
                    eventos.append((datetime(f.year, f.month, f.day, 6, 0), 0, id_cta, "nomina", sueldo, "Nomina " + empresa, None, None))
                    pago = f + timedelta(days=6)        #El alquiler/hipoteca a primeros del mes siguiente
                    if pago <= config["fecha_fin"]:
                        eventos.append((datetime(pago.year, pago.month, pago.day, 7, 30), 0, id_cta, "recibo", -cuota, vivienda, None, None))
                f = date(f.year + (f.month // 12), f.month % 12 + 1, 28)
    return eventos


def gen_transferencias(cuentas, clientes):
    #Las transferencias tambien son eventos, el estado final se decide al simular
    drows, eventos = [], []
    origenes = [c for c in cuentas if c[4] != "ahorro" and c[7] == "activa"]
    destinos = [c for c in cuentas if c[7] == "activa"]
    for i in range(1, config["n_transferencias"] + 1):
        cta = random.choice(origenes)
        f = hora_random(fecha_entre(max(cta[6], config["inicio_movs"]), config["fecha_fin"]), 7, 23)
        importe = random.randint(1000, 90000)
        concepto = random.choice(CONCEPTOS_TRANSF)
        if f.date() > config["fecha_fin"] - timedelta(days=2):
            estado = "pendiente"                        #Las de los ultimos 2 dias aun no se han ejecutado
        else:
            estado = "completada"
            eventos.append((f, 1, cta[0], "transferencia_emitida", -importe, "Transferencia: " + concepto, None, i))

        dest = random.choice(destinos) if random.random() < 0.30 else None
        if dest and dest[0] != cta[0] and dest[6] <= f.date():
            #Transferencia interna, a otra cuenta de PandaBank
            titular = clientes[dest[2] - 1]
            iban_dest, beneficiario = dest[1], f"{titular[2]} {titular[3]}"
            if estado == "completada":
                eventos.append((f, 2, dest[0], "transferencia_recibida", importe, "Transferencia recibida: " + concepto, None, i))
        else:
            iban_dest, beneficiario = fake.iban(), fake.name()      #Otro banco, este si con fake.iban()
        drows.append([i, cta[0], iban_dest, beneficiario, importe, concepto, f, estado])
    return drows, eventos


def gen_prestamos(clientes, cuentas, empleados):
    drows, eventos = [], []
    tramitan = [e[0] for e in empleados if e[7] in ("gestor", "director")]
    for i in range(1, config["n_prestamos"] + 1):
        cta = random.choice(cuentas)
        inicio = fecha_entre(max(cta[6], date(2018, 1, 1)), config["fecha_fin"])    #Nunca antes de abrir la cuenta
        importe = random.choice([3000, 6000, 10000, 15000, 20000, 30000, 45000, 60000])
        plazo = random.choice([12, 24, 36, 48, 60, 84, 120])
        #estado = random.choices(["estudio", "aprobado", "denegado", "amortizado"], weights=[10, 55, 15, 20])[0]
        #ADIOS ^ salian prestamos a 10 años amortizados que empezaron hace 2 meses, y otros "en estudio" desde 2019
        if (config["fecha_fin"] - inicio).days < 30:
            estado = random.choices(["estudio", "aprobado", "denegado"], weights=[60, 30, 10])[0]
        elif random.random() < 0.15:
            estado = "denegado"
        elif inicio + timedelta(days=plazo * 30) <= config["fecha_fin"]:
            estado = "amortizado"                       #Ya esta pagado entero
        else:
            estado = "aprobado"
        drows.append((i, cta[2], cta[0], random.choice(tramitan), importe,
                      round(random.uniform(3.5, 9.5), 3), plazo, inicio, estado))
        if estado == "aprobado" and inicio >= config["inicio_movs"]:
            eventos.append((datetime(inicio.year, inicio.month, inicio.day, 8, 0), 0, cta[0], "ingreso",
                            importe * 100, f"Abono prestamo {i}", None, None))
        #TODO: cuotas mensuales del prestamo, de momento no
    return drows, eventos


def simular_movimientos(cuentas, transferencias, eventos):
    #Se aplican TODOS los eventos en orden de fecha. Si un cargo deja la cuenta
    #en negativo no se hace (y si es una transferencia queda rechazada)
    saldos = {c[0]: 0 for c in cuentas}                 #Todo en centimos para no liarla con los float
    transf = {t[0]: t for t in transferencias}
    drows = []
    id_mov = 1
    for f, orden, id_cta, tipo, importe, concepto, id_tar, id_transf in sorted(eventos, key=lambda e: (e[0], e[1])):
        if importe < 0 and saldos[id_cta] + importe < 0:
            if id_transf:
                transf[id_transf][7] = "rechazada"
            continue
        if tipo == "transferencia_recibida" and transf[id_transf][7] == "rechazada":
            continue                                    #Si el origen no tenia pasta no llega nada
        saldos[id_cta] += importe
        drows.append((id_mov, id_cta, id_tar, id_transf, f, tipo, cent(importe), cent(saldos[id_cta]), concepto))
        id_mov += 1
    for cta in cuentas:
        cta[5] = cent(saldos[cta[0]])
    for t in transferencias:
        t[4] = cent(t[4])
    return drows


def cent(c):
    return Decimal(c) / 100


def hashear(password):
    #TODO: M3 -> bcrypt con salt. sha256 a pelo NO VALE para contraseñas, esto es temporal
    return hashlib.sha256(password.encode("utf-8")).hexdigest()


def gen_usuarios(clientes, empleados):
    #Todos los empleados tienen usuario, los clientes casi todos (banca online)
    #Los 4 usuarios demo son los primeros de cada rol, con la pass del .env
    drows = []
    usados = set()
    rol_puesto = {"sistemas": "admin", "auditor": "auditor", "director": "empleado", "gestor": "empleado", "cajero": "empleado"}
    demos = {"admin": "admin.demo", "auditor": "auditor.demo", "empleado": "empleado.demo", "cliente": "cliente.demo"}
    id_usr = 1

    for emp in empleados:
        rol = rol_puesto[emp[7]]
        usuario = None
        if rol != "empleado" or emp[7] == "gestor":     #empleado.demo que sea gestor, que tiene clientes (vistas M1)
            usuario = demos.pop(rol, None)
        if usuario:
            password = config["demo_password"]
        else:
            usuario = f"{sin_tildes(emp[3])[0]}{sin_tildes(emp[4].split()[0])}{emp[0]}"   #mledesma1
            password = secrets.token_urlsafe(16)        #Nadie la sabe y nadie la necesita
        usados.add(usuario)
        alta = datetime.combine(max(emp[9], config["inicio_movs"]), datetime.min.time())
        drows.append([id_usr, usuario, hashear(password), rol, None, emp[0], 1, 0, None, alta])
        id_usr += 1

    for cli in clientes:
        if cli[0] != 1 and random.random() > 0.85:
            continue                                    #Sin banca online
        usuario = demos.pop("cliente", None)
        if usuario:
            password = config["demo_password"]
        else:
            while True:
                usuario = f"{sin_tildes(cli[2])}.{sin_tildes(cli[3].split()[0])}{random.randint(1, 999)}"[:50]
                if usuario not in usados:
                    break
            password = secrets.token_urlsafe(16)
        usados.add(usuario)
        activo = random.choices([1, 0], weights=[97, 3])[0]
        alta = datetime.combine(max(cli[11], config["inicio_movs"]), datetime.min.time())
        drows.append([id_usr, usuario, hashear(password), "cliente", cli[0], None, activo, 0, None, alta])
        id_usr += 1
    return drows


ACCIONES = {
    "cliente":  ["CONSULTA_SALDO", "CONSULTA_MOVIMIENTOS", "CONSULTA_MOVIMIENTOS", "CONSULTA_TRANSFERENCIAS", "CONSULTA_TARJETAS"],
    "empleado": ["CONSULTA_CLIENTE", "CONSULTA_CLIENTE", "CONSULTA_MOVIMIENTOS", "MODIFICAR_CLIENTE", "ALTA_CUENTA"],
    "auditor":  ["CONSULTA_AUDITORIA", "EXPORTAR_AUDITORIA"],
    "admin":    ["ALTA_USUARIO", "BLOQUEO_USUARIO", "CONSULTA_AUDITORIA"],
}
TABLA_ACCION = {"CONSULTA_SALDO": "cuentas", "CONSULTA_MOVIMIENTOS": "movimientos", "CONSULTA_TRANSFERENCIAS": "transferencias",
                "CONSULTA_TARJETAS": "tarjetas", "CONSULTA_CLIENTE": "clientes", "MODIFICAR_CLIENTE": "clientes",
                "ALTA_CUENTA": "cuentas", "ALTA_USUARIO": "usuarios", "BLOQUEO_USUARIO": "usuarios",
                "CONSULTA_AUDITORIA": "auditoria", "EXPORTAR_AUDITORIA": "auditoria"}


def gen_auditoria(usuarios):
    #Log del ultimo mes: sesiones normales + algun login fallido + un intento de fuerza bruta
    #Tambien rellena ultimo_login e intentos_fallidos de usuarios para que cuadre con el log
    eventos = []
    desde = config["fecha_fin"] - timedelta(days=30)
    activos = [u for u in usuarios if u[6] == 1]
    ips = {}
    for u in activos:
        ips[u[0]] = fake.ipv4_public() if u[3] == "cliente" else f"10.20.{random.randint(1, 8)}.{random.randint(10, 250)}"

    for _ in range(config["n_sesiones"]):
        u = random.choice(activos)
        f = hora_random(fecha_entre(desde, config["fecha_fin"]), 7, 23)
        ip = ips[u[0]]
        for _ in range(random.choices([0, 1, 2], weights=[85, 10, 5])[0]):
            eventos.append([u[0], f, "LOGIN_FAIL", "usuarios", u[0], ip, "Contraseña incorrecta"])
            f += timedelta(seconds=random.randint(5, 40))
        eventos.append([u[0], f, "LOGIN_OK", "usuarios", u[0], ip, None])
        for _ in range(random.randint(1, 3)):
            f += timedelta(seconds=random.randint(10, 300))
            accion = random.choice(ACCIONES[u[3]])
            eventos.append([u[0], f, accion, TABLA_ACCION[accion], None, ip, None])

    #Fuerza bruta desde una IP de fuera contra usuarios que no existen
    f = hora_random(fecha_entre(desde, config["fecha_fin"]), 2, 4)
    ip_mala = fake.ipv4_public()
    for _ in range(25):
        nombre = random.choice(["admin", "root", "administrador", "test", "pandabank"])
        eventos.append([None, f, "LOGIN_FAIL", "usuarios", None, ip_mala, f"Usuario inexistente: {nombre}"])
        f += timedelta(seconds=random.randint(1, 4))

    eventos.sort(key=lambda e: e[1])
    por_id = {u[0]: u for u in usuarios}
    for id_usr, f, accion, *_ in eventos:
        if id_usr is None:
            continue
        if accion == "LOGIN_OK":
            por_id[id_usr][8] = f
            por_id[id_usr][7] = 0
        elif accion == "LOGIN_FAIL":
            por_id[id_usr][7] += 1
    #print(eventos[:5])
    return [[i] + e for i, e in enumerate(eventos, start=1)]


#-------------------------------------------------------------------------
# INSERTS
#-------------------------------------------------------------------------
TABLAS = ["sucursales", "empleados", "clientes", "usuarios", "cuentas", "tarjetas", "transferencias", "movimientos", "prestamos", "auditoria"]


def limpiar(cur):
    #Solo con --force, se borra todo y se genera de cero
    #M2: DELETE y no TRUNCATE. TRUNCATE pide el privilegio DROP (o sea, poder tirar la tabla) y la cuenta
    #de carga no tiene DDL. TABLAS al reves ya va de hijas a madres, sin tocar FOREIGN_KEY_CHECKS
    #OJITO: DELETE no reinicia el AUTO_INCREMENT. Da igual para el seed (mete los ids a mano), pero despues de
    #las pruebas de M1 la siguiente transferencia ya no es la 601
    for tabla in reversed(TABLAS):
        cur.execute(f"DELETE FROM {tabla}")


def resumen(cur):
    #Conteo final, para ver de un vistazo que pasamos de las 500 filas
    total = 0
    print("[SEED] ------------------------------")
    for tabla in TABLAS:
        cur.execute(f"SELECT COUNT(*) FROM {tabla}")
        crows = cur.fetchone()[0]
        total += crows
        print(f"[SEED]   {tabla:<18}{crows:>8}")
    print(f"[SEED]   {'TOTAL':<18}{total:>8}")


def insertar(cur, sql, drows):
    cur.executemany(sql, drows)
    print(f"[SEED] {len(drows)} filas -> {sql.split()[2]}")
    #print(drows)                                       #DEBUG, escupe 7000 lineas a la terminal
    if DEBUG_MODE:
        print("        ej:", drows[0])
    return len(drows)


def main():
    if not config["demo_password"]:
        print("[SEED] NO_DEMO_PASSWORD: falta DEMO_PASSWORD en el .env")
        return "NO_DEMO_PASSWORD"
    cnx = conectar()
    if cnx is None:
        return "NO_DB_CONNECTION"
    cur = cnx.cursor()

    #Si ya hay datos no se toca nada, si no cada docker compose up regeneraba la BD entera
    force = "--force" in sys.argv
    cur.execute("SELECT COUNT(*) FROM clientes")
    crows = cur.fetchone()[0]
    if crows > 0 and not force:
        print(f"[SEED] Ya hay {crows} clientes, no hago nada (usa --force para regenerar)")
        cnx.close()
        return "ALREADY_SEEDED"

    sucursales = gen_sucursales()
    empleados = gen_empleados(sucursales)
    clientes = gen_clientes(empleados)
    usuarios = gen_usuarios(clientes, empleados)
    cuentas = gen_cuentas(clientes, sucursales)
    tarjetas = gen_tarjetas(cuentas)
    eventos = gen_eventos(cuentas, tarjetas)
    transferencias, ev_transf = gen_transferencias(cuentas, clientes)
    prestamos, ev_prest = gen_prestamos(clientes, cuentas, empleados)
    movimientos = simular_movimientos(cuentas, transferencias, eventos + ev_transf + ev_prest)
    auditoria = gen_auditoria(usuarios)
    #print(len(eventos), len(ev_transf), len(ev_prest))

    try:
        if force:
            limpiar(cur)
        insertar(cur, "INSERT INTO sucursales (id_sucursales, codigo, nombre, direccion, ciudad, telefono) VALUES (%s,%s,%s,%s,%s,%s)", sucursales)
        insertar(cur, "INSERT INTO empleados (id_empleados, id_sucursales, dni, nombre, apellidos, correo, telefono, puesto, salario, fecha_alta) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)", empleados)
        insertar(cur, "INSERT INTO clientes (id_clientes, dni, nombre, apellidos, fecha_nacimiento, correo, telefono, direccion, ciudad, codigo_postal, id_empleados, fecha_alta) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)", clientes)
        insertar(cur, "INSERT INTO usuarios (id_usuarios, usuario, contraseña, rol, id_clientes, id_empleados, activo, intentos_fallidos, ultimo_login, fecha_creacion) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)", usuarios)
        insertar(cur, "INSERT INTO cuentas (id_cuentas, iban, id_clientes, id_sucursales, tipo, saldo, fecha_apertura, estado) VALUES (%s,%s,%s,%s,%s,%s,%s,%s)", cuentas)
        insertar(cur, "INSERT INTO tarjetas (id_tarjetas, id_cuentas, numero, tipo, caducidad, limite_diario, estado) VALUES (%s,%s,%s,%s,%s,%s,%s)", tarjetas)
        insertar(cur, "INSERT INTO transferencias (id_transferencias, id_cuentas_origen, iban_destino, beneficiario, importe, concepto, fecha, estado) VALUES (%s,%s,%s,%s,%s,%s,%s,%s)", transferencias)
        insertar(cur, "INSERT INTO movimientos (id_movimientos, id_cuentas, id_tarjetas, id_transferencias, fecha, tipo, importe, saldo_resultante, concepto) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)", movimientos)
        insertar(cur, "INSERT INTO prestamos (id_prestamos, id_clientes, id_cuentas, id_empleados, importe, tipo_interes, plazo_meses, fecha_inicio, estado) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)", prestamos)
        insertar(cur, "INSERT INTO auditoria (id_auditoria, id_usuarios, fecha, accion, tabla_afectada, id_registro, ip, detalle) VALUES (%s,%s,%s,%s,%s,%s,%s,%s)", auditoria)
        cnx.commit()
        resumen(cur)
    except mysql.connector.Error as e:
        cnx.rollback()
        print("[SEED] SOMETHING_WENT_WRONG:", e)
        return "SOMETHING_WENT_WRONG"
    finally:
        cnx.close()
    return "SUCCESS"


if __name__ == "__main__":
    outp = main()
    print("[SEED]", outp)
    sys.exit(0 if outp in ("SUCCESS", "ALREADY_SEEDED") else 1)
