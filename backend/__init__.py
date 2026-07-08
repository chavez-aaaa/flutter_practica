from flask import Flask, request, jsonify
from flask_cors import CORS
from config import get_connection

app = Flask(__name__)
CORS(app)


@app.route("/")
def inicio():
    return jsonify({
        "mensaje": "API GPS funcionando"
    })


@app.route("/api/location", methods=["POST"])
def guardar():

    data = request.get_json()

    if not data:
        return jsonify({
            "error": "No se recibieron datos"
        }), 400

    conexion = get_connection()

    try:

        with conexion.cursor() as cursor:

            sql = """
            INSERT INTO coordenadasGPS
            (
                latitude,
                longitude,
                accuracy,
                altitude,
                speed,
                heading,
                fecha
            )
            VALUES
            (
                %s,%s,%s,%s,%s,%s,%s
            )
            """

            cursor.execute(sql, (

                data.get("latitude"),
                data.get("longitude"),
                data.get("accuracy"),
                data.get("altitude"),
                data.get("speed"),
                data.get("heading"),
                data.get("timestamp")

            ))

        conexion.commit()

        return jsonify({

            "success": True,
            "mensaje": "Coordenadas guardadas"

        })

    except Exception as e:

        return jsonify({

            "success": False,
            "error": str(e)

        }), 500

    finally:

        conexion.close()


if __name__ == "__main__":
    app.run(debug=True)