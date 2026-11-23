def calculate_fare(distance_km: float, rate_per_km: float) -> float:
    if distance_km < 0 or rate_per_km < 0:
        raise ValueError("Distance and rate must be non-negative")
    total = distance_km * rate_per_km
    return round(total, 2)


def get_bike_status(bike_id: str, repo) -> str:
    data = repo.find_by_id(bike_id)
    if not data:
        return "unknown"
    return data.get("status", "available")
