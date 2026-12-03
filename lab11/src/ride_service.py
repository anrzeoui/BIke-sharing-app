"""
Ride service module for calculating fares and checking bike status.
"""

def calculate_fare(distance_km: float, rate_per_km: float) -> float:
    """
    Calculate the total fare based on distance and rate per km.

    Args:
        distance_km (float): The distance traveled in kilometers.
        rate_per_km (float): The rate charged per kilometer.

    Returns:
        float: The total fare rounded to 2 decimal places.

    Raises:
        ValueError: If distance or rate is negative.
    """
    if distance_km < 0 or rate_per_km < 0:
        raise ValueError("Distance and rate must be non-negative")
    total = distance_km * rate_per_km
    return round(total, 2)


def get_bike_status(bike_id: str, repo) -> str:
    """
    Retrieve the status of a bike by its ID.

    Args:
        bike_id (str): The unique identifier of the bike.
        repo: The repository object used to find the bike data.

    Returns:
        str: The status of the bike, or "unknown" if not found.
    """
    data = repo.find_by_id(bike_id)
    if not data:
        return "unknown"
    return data.get("status", "available")
