from unittest.mock import MagicMock
import pytest

from src.rental_calculator import calculate_rental_cost, create_rental_invoice


# 1) Хэвийн тохиолдол #1 (AAA)
def test_calculate_rental_cost_standard():
    # Arrange
    minutes = 30
    rate = 150

    # Act
    result = calculate_rental_cost(minutes=minutes, rate_per_minute=rate)

    # Assert
    assert result == 4500.0


# 2) Хэвийн тохиолдол #2: Хөнгөлөлттэй тооцоолол (AAA)
def test_calculate_rental_cost_with_discount():
    # Arrange
    minutes = 40
    rate = 200
    discount = 20

    # Act
    result = calculate_rental_cost(
        minutes=minutes, rate_per_minute=rate, discount_percent=discount
    )

    # Assert
    assert result == 6400.0


# 3) Edge case #1: 0 минут буюу эхлэлийн утга
def test_calculate_rental_cost_zero_minutes():
    # Arrange & Act
    result = calculate_rental_cost(minutes=0, rate_per_minute=150, discount_percent=10)

    # Assert
    assert result == 0.0


# 4) Edge case #2: Сөрөг хугацаа үед ValueError үүсгэх
def test_calculate_rental_cost_negative_minutes_raises():
    # Arrange, Act & Assert
    with pytest.raises(ValueError):
        calculate_rental_cost(minutes=-5, rate_per_minute=150)


# 5) Mock тест: Гадаад pricing_repo хамаарлыг mock-оор тусгаарлах
def test_create_rental_invoice_with_mock():
    # Arrange
    mock_repo = MagicMock()
    mock_repo.get_bike_pricing.return_value = {
        "rate_per_minute": 100,
        "discount_percent": 10,
    }
    mock_repo.save_invoice.side_effect = lambda inv: {"id": "inv-101", **inv}

    # Act
    invoice = create_rental_invoice(
        user_id="user-1",
        bike_id="bike-9",
        minutes=20,
        pricing_repo=mock_repo,
    )

    # Assert
    mock_repo.get_bike_pricing.assert_called_once_with("bike-9")
    assert invoice["amount"] == 1800.0
    mock_repo.save_invoice.assert_called_once()
