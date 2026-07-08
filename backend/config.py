import pymysql

HOST = "mysql-bdflutter.alwaysdata.net"
# PORT = 3306

DATABASE = "bdflutter_gps"

USER = "bdflutter"

PASSWORD = "bdflutter_gps"


def get_connection():
    return pymysql.connect(
        host=HOST,
        user=USER,
        password=PASSWORD,
        database=DATABASE,
        port=PORT,
        cursorclass=pymysql.cursors.DictCursor
    )