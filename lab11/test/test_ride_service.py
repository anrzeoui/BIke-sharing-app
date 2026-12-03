"""
Unit tests for the ride_service module.
"""
from unittest.mock import MagicMock
import pytest

from src.ride_service import calculate_fare, get_bike_status


def test_calculate_fare_normal():
    """Test fare calculation for a normal scenario."""
    assert calculate_fare(10, 300) == 3000.0


def test_calculate_fare_negative_raises():
    """Test that a ValueError is raised for negative inputs."""
    with pytest.raises(ValueError):
        calculate_fare(-2, 300)


def test_get_bike_status_mock():
    """Test getting bike status using a mocked repository."""
    mock_repo = MagicMock()
    mock_repo.find_by_id.return_value = {"status": "rented"}
    assert get_bike_status("b1", mock_repo) == "rented"
