def calculate_rental_cost(
    minutes: float, rate_per_minute: float, discount_percent: float = 0.0
) -> float:
    if minutes < 0 or rate_per_minute < 0:
        raise ValueError("Minutes and rate_per_minute cannot be negative")

    if discount_percent < 0 or discount_percent > 100:
        raise ValueError("Discount must be between 0 and 100")

    raw_total = minutes * rate_per_minute
    discounted_total = raw_total * (1 - discount_percent / 100.0)
    return round(discounted_total, 2)


def create_rental_invoice(
    user_id: str, bike_id: str, minutes: float, pricing_repo
) -> dict:
    pricing = pricing_repo.get_bike_pricing(bike_id)
    amount = calculate_rental_cost(
        minutes=minutes,
        rate_per_minute=pricing["rate_per_minute"],
        discount_percent=pricing.get("discount_percent", 0.0),
    )
    invoice = {
        "user_id": user_id,
        "bike_id": bike_id,
        "minutes": minutes,
        "amount": amount,
    }
    return pricing_repo.save_invoice(invoice)
