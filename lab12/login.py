import re

MIN_PASSWORD_LENGTH = 8
_USERNAME_PATTERN = re.compile(r"[A-Za-z0-9_]{3,20}")
_DIGITS = "0123456789"


def validate_login(username: str, password: str) -> bool:
    """Нэвтрэх нэр, нууц үгийг шалгана.

    Args:
        username: 3-20 тэмдэгт, зөвхөн латин үсэг (A-Z, a-z), тоо (0-9), "_".
        password: 8+ тэмдэгт, 1+ том үсэг, 1+ жижиг үсэг, 1+ тоо (0-9).
            Том/жижиг үсгийг Unicode-оор шалгана (кирилл ч тооцогдоно).

    Returns:
        Бүх дүрэм хангагдвал True, үгүй бол False.

    Raises:
        TypeError: username эсвэл password нь str биш бол.
    """
    if not isinstance(username, str):
        raise TypeError("username нь str байх ёстой")
    if not isinstance(password, str):
        raise TypeError("password нь str байх ёстой")

    if not _USERNAME_PATTERN.fullmatch(username):
        return False

    return (
        len(password) >= MIN_PASSWORD_LENGTH
        and any(c.isupper() for c in password)
        and any(c.islower() for c in password)
        and any(c in _DIGITS for c in password)
    )
