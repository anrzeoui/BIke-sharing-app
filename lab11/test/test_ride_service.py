from unittest.mock import MagicMock
import pytest

from src.ride_service import calculate_fare, get_bike_status


def test_calculate_fare_normal():
    assert calculate_fare(10, 300) == 3000.0


def test_calculate_fare_negative_raises():
    with pytest.raises(ValueError):
        calculate_fare(-2, 300)


def test_get_bike_status_mock():
    mock_repo = MagicMock()
    mock_repo.find_by_id.return_value = {"status": "rented"}
    assert get_bike_status("b1", mock_repo) == "rented"
