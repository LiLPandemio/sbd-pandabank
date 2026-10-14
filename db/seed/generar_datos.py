# +-----------------------------------------------------------------------+
# |  @author     Marc Moreno (LiLPandemio), Adria Vidosa (Aty)            |
# |  @email      marc.moreno@estudiant.enti.cat                           |
# |              adria.vidosa@estudiant.enti.cat                          |
# |  @project    sbd-pandabank                                            |
# +-----------------------------------------------------------------------+
# Generador de datos sinteticos de PandaBank. Todo sale de Faker, aqui no
# hay ni un dato real. Se lanza a mano con el compose levantado:
#   python db/seed/generar_datos.py
# OJITO: borra todo lo que haya en las tablas antes de insertar

import os
import sys
import random
import unicodedata
from datetime import date, datetime, timedelta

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
config["fecha_fin"]       = date(2026, 10, 12)          #Los datos llegan hasta aqui

#Database configuration
database = {}
database["host"]          = os.getenv("DB_HOST", "127.0.0.1")
database["port"]          = int(os.getenv("DB_PORT", "3306"))
database["user"]          = os.getenv("MYSQL_USER")     #NUNCA root
database["password"]      = os.getenv("MYSQL_PASSWORD")
database["database"]      = os.getenv("MYSQL_DATABASE", "pandabank")

fake = Faker(config["locale"])
Faker.seed(config["semilla"])
random.seed(config["semilla"])

CIUDADES_SUCURSALES = ["Barcelona", "Madrid", "Valencia", "Sevilla", "Bilbao", "Zaragoza", "Malaga", "Girona"]


def conectar():
    try:
        cnx = mysql.connector.connect(**database)
        return cnx
    except mysql.connector.Error as e:
        print("[SEED] NO_DB_CONNECTION:", e)
        return None


def sin_tildes(txt):
    #Para usuarios y correos, "Begoña Gómez" -> "begona.gomez"
    txt = unicodedata.normalize("NFKD", txt).encode("ascii", "ignore").decode("ascii")
    return txt.lower().replace(" ", "")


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
    drows = []
    id_cta = 1
    for cli in clientes:
        n = random.choices([1, 2, 3], weights=[70, 25, 5])[0]
        for _ in range(n):
            tipo = random.choices(["corriente", "nomina", "ahorro"], weights=[50, 35, 15])[0]
            apertura = fecha_entre(cli[11], config["fecha_fin"])
            saldo = round(random.uniform(0, 25000), 2)
            drows.append((id_cta, fake.iban(), cli[0], random.choice(sucursales)[0], tipo, saldo, apertura, "activa"))
            id_cta += 1
    return drows


def gen_tarjetas(cuentas):
    drows = []
    id_tar = 1
    for cta in cuentas:
        if cta[4] == "ahorro":
            continue                                    #Las de ahorro no llevan tarjeta
        for _ in range(random.choices([0, 1, 2], weights=[20, 60, 20])[0]):
            caducidad = fecha_entre(date(2025, 1, 1), date(2030, 12, 31))
            estado = "caducada" if caducidad < config["fecha_fin"] else "activa"
            drows.append((id_tar, cta[0], fake.credit_card_number(card_type="visa16"),
                          random.choice(["debito", "credito"]), caducidad, random.choice([300, 600, 1000]), estado))
            id_tar += 1
    return drows


CONCEPTOS = {
    "ingreso":                ["Ingreso en efectivo", "Ingreso cheque", "Bizum recibido"],
    "reintegro":              ["Reintegro cajero", "Reintegro ventanilla"],
    "pago_tarjeta":           ["Mercadona", "Amazon", "Gasolinera Repsol", "Zara", "Restaurante", "Farmacia", "Spotify", "Renfe"],
    "recibo":                 ["Recibo luz", "Recibo agua", "Recibo movil", "Recibo gimnasio", "Seguro hogar"],
    "nomina":                 ["Nomina"],
    "comision":               ["Comision mantenimiento"],
}


def gen_movimientos(cuentas, tarjetas):
    drows = []
    id_mov = 1
    for cta in cuentas:
        saldo = 0
        n = random.randint(5, 30)
        fechas = sorted(fecha_entre(cta[6], config["fecha_fin"]) for _ in range(n))
        for f in fechas:
            tipo = random.choice(list(CONCEPTOS.keys()))
            if tipo in ("ingreso", "nomina"):
                importe = round(random.uniform(50, 2500), 2)
            else:
                importe = -round(random.uniform(5, 400), 2)
            saldo = round(saldo + importe, 2)
            hora = datetime(f.year, f.month, f.day, random.randint(7, 22), random.randint(0, 59))
            drows.append((id_mov, cta[0], None, hora, tipo, importe, saldo, random.choice(CONCEPTOS[tipo])))
            id_mov += 1
    #TODO: id_tarjetas en los pagos con tarjeta
    return drows


#-------------------------------------------------------------------------
# INSERTS
#-------------------------------------------------------------------------
def limpiar(cur):
    #Cada vez que se lanza se borra todo y se genera de cero
    cur.execute("SET FOREIGN_KEY_CHECKS = 0")
    for tabla in ["auditoria", "prestamos", "movimientos", "transferencias", "tarjetas", "cuentas", "usuarios", "clientes", "empleados", "sucursales"]:
        cur.execute(f"TRUNCATE TABLE {tabla}")
    cur.execute("SET FOREIGN_KEY_CHECKS = 1")


def insertar(cur, sql, drows):
    cur.executemany(sql, drows)
    print(f"[SEED] {len(drows)} filas -> {sql.split()[2]}")
    print(drows)                                        #DEBUG
    return len(drows)


def main():
    cnx = conectar()
    if cnx is None:
        return "NO_DB_CONNECTION"
    cur = cnx.cursor()

    sucursales = gen_sucursales()
    empleados = gen_empleados(sucursales)
    clientes = gen_clientes(empleados)
    cuentas = gen_cuentas(clientes, sucursales)
    tarjetas = gen_tarjetas(cuentas)
    movimientos = gen_movimientos(cuentas, tarjetas)

    try:
        limpiar(cur)
        insertar(cur, "INSERT INTO sucursales (id_sucursales, codigo, nombre, direccion, ciudad, telefono) VALUES (%s,%s,%s,%s,%s,%s)", sucursales)
        insertar(cur, "INSERT INTO empleados (id_empleados, id_sucursales, dni, nombre, apellidos, correo, telefono, puesto, salario, fecha_alta) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)", empleados)
        insertar(cur, "INSERT INTO clientes (id_clientes, dni, nombre, apellidos, fecha_nacimiento, correo, telefono, direccion, ciudad, codigo_postal, id_empleados, fecha_alta) VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s)", clientes)
        insertar(cur, "INSERT INTO cuentas (id_cuentas, iban, id_clientes, id_sucursales, tipo, saldo, fecha_apertura, estado) VALUES (%s,%s,%s,%s,%s,%s,%s,%s)", cuentas)
        insertar(cur, "INSERT INTO tarjetas (id_tarjetas, id_cuentas, numero, tipo, caducidad, limite_diario, estado) VALUES (%s,%s,%s,%s,%s,%s,%s)", tarjetas)
        insertar(cur, "INSERT INTO movimientos (id_movimientos, id_cuentas, id_tarjetas, fecha, tipo, importe, saldo_resultante, concepto) VALUES (%s,%s,%s,%s,%s,%s,%s,%s)", movimientos)
        cnx.commit()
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
    sys.exit(0 if outp == "SUCCESS" else 1)
