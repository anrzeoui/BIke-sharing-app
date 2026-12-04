import pytest
from login import validate_login


def test_valid():
    assert validate_login("bat_01", "Passw0rdX") is True

def test_username_min_boundary():
    assert validate_login("abc", "Passw0rdX") is True
    assert validate_login("ab", "Passw0rdX") is False

def test_username_max_boundary():
    assert validate_login("a" * 20, "Passw0rdX") is True
    assert validate_login("a" * 21, "Passw0rdX") is False

def test_username_invalid_chars():
    assert validate_login("bat bold", "Passw0rdX") is False
    assert validate_login("bat$", "Passw0rdX") is False

def test_username_trailing_newline():
    assert validate_login("bat\n", "Passw0rdX") is False

def test_username_cyrillic_lookalike():
    assert validate_login("b\u0430t", "Passw0rdX") is False  # кирилл "а"

def test_empty_values():
    assert validate_login("", "Passw0rdX") is False
    assert validate_login("bat", "") is False

def test_password_min_boundary():
    assert validate_login("bat", "Passw0r") is False   # 7
    assert validate_login("bat", "Passw0rd") is True   # 8

def test_password_too_short():
    assert validate_login("bat", "Pass0rd") is False

@pytest.mark.parametrize("pw", ["password1", "PASSWORD1", "Password"])
def test_password_missing_class(pw):
    assert validate_login("bat", pw) is False

def test_password_non_ascii_digit_not_counted():
    assert validate_login("bat", "Abcdefg\u00b2") is False  # "²"

@pytest.mark.parametrize("u,p", [
    (None, "Passw0rdX"),
    ("bat", None),
    (None, None),
    (123, "Passw0rdX"),
    ("bat", 12345678),
    ("bat", b"Passw0rdX"),
    (["a", "b", "c"], "Passw0rdX"),
])
def test_wrong_type_raises(u, p):
    with pytest.raises(TypeError):
        validate_login(u, p)
