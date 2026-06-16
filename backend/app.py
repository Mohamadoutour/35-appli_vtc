from flask import Flask, request, jsonify
from flask_cors import CORS
import json
from datetime import datetime
import os # Added import

app = Flask(__name__)
CORS(app)

# In-memory data store
locations_data = []

# Load mileage scale data
BAREME_KILOMETRIQUE = {}

def load_bareme():
    global BAREME_KILOMETRIQUE
    try:
        # Construct absolute path to the JSON file
        json_file_path = os.path.join(os.path.dirname(__file__), 'bareme_kilometrique.json')
        with open(json_file_path, 'r') as f:
            data = json.load(f)
            BAREME_KILOMETRIQUE["parametres_globaux"] = data.get("parametres_globaux", {})
            
            # Temporarily store baremes and process copies
            processed_baremes = {}
            for year, bareme_data in data.get("baremes", {}).items():
                if isinstance(bareme_data, str) and bareme_data.startswith("copy_"):
                    source_year = bareme_data.split("_")[1]
                    if source_year in data.get("baremes", {}): # Check in raw data first
                        processed_baremes[year] = data["baremes"][source_year] # Copy from raw data
                    else:
                        print(f"Warning: Source year {source_year} not found for copy in {year}")
                else:
                    processed_baremes[year] = bareme_data
            BAREME_KILOMETRIQUE["baremes"] = processed_baremes # Assign processed baremes

        print("Bareme kilometrique loaded successfully.")
    except FileNotFoundError:
        print("Error: bareme_kilometrique.json not found.")
    except json.JSONDecodeError:
        print("Error: Could not decode bareme_kilometrique.json. Invalid JSON format.")
    except Exception as e:
        print(f"An unexpected error occurred while loading bareme: {e}")

# Load bareme at startup
load_bareme()

@app.route("/sync", methods=["POST"])
def sync_data():
    data = request.get_json()
    if not data or not isinstance(data, list):
        return jsonify({"error": "Invalid data format, expected a list of location logs"}), 400
    
    # Basic validation for expected keys in the first item
    if data:
        expected_keys = ["ID", "Timestamp", "Latitude", "Longitude", "Adresse", "Kilométrage", "Type Log", "Session ID", "Course ID", "Est Synchronisé"]
        if not all(key in data[0] for key in expected_keys):
            return jsonify({"error": "Missing keys in data"}), 400

    print(f"Received data: {data}")
    locations_data.extend(data)
    
    return jsonify({"status": "success", "message": f"{len(data)} records synchronized"}), 201

@app.route("/locations", methods=["GET"])
def get_locations():
    return jsonify(locations_data)

@app.route("/stats", methods=["GET"])
def get_stats():
    sessions = {}
    for log in locations_data:
        session_id = log.get("Session ID")
        if session_id:
            if session_id not in sessions:
                sessions[session_id] = {"start_km": None, "end_km": None, "start_time": None}
            
            if log["Type Log"] == "START_SESSION":
                try:
                    sessions[session_id]["start_km"] = float(log["Kilométrage"])
                    sessions[session_id]["start_time"] = log["Timestamp"]
                except (ValueError, TypeError):
                    pass  # Ignore if conversion fails
            elif log["Type Log"] == "END_SESSION":
                try:
                    sessions[session_id]["end_km"] = float(log["Kilométrage"])
                except (ValueError, TypeError):
                    pass  # Ignore if conversion fails

    session_mileage = []
    for session_id, data in sessions.items():
        if data["start_km"] is not None and data["end_km"] is not None:
            session_mileage.append({
                "session_id": session_id,
                "mileage": data["end_km"] - data["start_km"],
                "start_time": data["start_time"]
            })
    
    current_month = datetime.now().month
    current_year = datetime.now().year

    monthly_mileage = 0
    yearly_mileage = 0

    for session in session_mileage:
        session_time = datetime.fromisoformat(session["start_time"])
        if session_time.year == current_year:
            yearly_mileage += session["mileage"]
            if session_time.month == current_month:
                monthly_mileage += session["mileage"]
    
    yearly_mileage_breakdown = {}
    for session in session_mileage:
        session_year = datetime.fromisoformat(session["start_time"]).year
        if session_year not in yearly_mileage_breakdown:
            yearly_mileage_breakdown[session_year] = 0
        yearly_mileage_breakdown[session_year] += session["mileage"]

    min_timestamp = None
    if locations_data:
        # Find the earliest timestamp across all location logs
        timestamps = [log["Timestamp"] for log in locations_data if "Timestamp" in log]
        if timestamps:
            min_timestamp = min(timestamps)

    return jsonify({
        "session_mileage": session_mileage,
        "monthly_mileage": monthly_mileage,
        "yearly_mileage": yearly_mileage,
        "start_date": min_timestamp,
        "yearly_mileage_breakdown": yearly_mileage_breakdown
    })

@app.route("/calculate-mileage", methods=["POST"])
def calculate_mileage():
    data = request.get_json()
    distance = data.get("distance")
    fiscal_power_str = data.get("fiscal_power")
    is_electric = data.get("is_electric", False)
    fiscal_year = data.get("fiscal_year")

    if not all([distance, fiscal_power_str, fiscal_year]):
        return jsonify({"error": "Missing required parameters: distance, fiscal_power, fiscal_year"}), 400
    
    try:
        distance = float(distance)
        fiscal_power = int(fiscal_power_str)
        fiscal_year = str(fiscal_year)
    except (ValueError, TypeError):
        return jsonify({"error": "Invalid data types for parameters"}), 400

    baremes_for_year = BAREME_KILOMETRIQUE["baremes"].get(fiscal_year)
    if not baremes_for_year:
        return jsonify({"error": f"Bareme data not found for year {fiscal_year}"}), 404
    
    # Convert fiscal_power to the string keys used in the bareme (e.g., "5CV")
    fiscal_power_key = f"{fiscal_power}CV"

    # Check for "7CV" and above
    if fiscal_power >= 7:
        fiscal_power_key = "7CV"

    coefficients = baremes_for_year.get(fiscal_power_key)
    if not coefficients:
        return jsonify({"error": f"Coefficient data not found for fiscal power {fiscal_power_key} in year {fiscal_year}"}), 404

    # Calculation logic based on distance ranges
    # d = distance
    # coeff_1 (d), coeff_2 (d*a+b), coeff_3 (d*a+b+c), coeff_4 (d) simplified
    coeff = 0
    if distance <= 5000:
        coeff = coefficients[0]
        subtotal = distance * coeff
    elif distance <= 20000:
        coeff = coefficients[1]
        fixed_part = coefficients[2]
        subtotal = (distance * coeff) + fixed_part
    else:
        coeff = coefficients[3]
        subtotal = distance * coeff
    
    # Apply electric vehicle majoration
    electric_majoration_amount = 0
    if is_electric:
        majoration_factor = BAREME_KILOMETRIQUE["parametres_globaux"].get("majoration_electrique", 1.0)
        electric_majoration_amount = subtotal * (majoration_factor - 1)
        total_final = subtotal * majoration_factor
    else:
        total_final = subtotal

    return jsonify({
        "distance": distance,
        "fiscal_power": fiscal_power_str,
        "is_electric": is_electric,
        "fiscal_year": fiscal_year,
        "coefficient_applied": coeff,
        "subtotal": round(subtotal, 2),
        "electric_majoration_amount": round(electric_majoration_amount, 2),
        "total_final": round(total_final, 2)
    })

@app.route("/")
def index():
    return "Hello, World!"

if __name__ == "__main__":
    app.run(debug=True, port=5002)
