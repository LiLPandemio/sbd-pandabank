#Prueba rapida de conexion, TODO: BORRAR cuando el seed funcione
import os
import mysql.connector
from dotenv import load_dotenv

load_dotenv()
cnx = mysql.connector.connect(host="127.0.0.1", port=3306, user=os.getenv("MYSQL_USER"), password=os.getenv("MYSQL_PASSWORD"), database="pandabank")
cur = cnx.cursor()
cur.execute("SHOW TABLES")
print(cur.fetchall())
cnx.close()
