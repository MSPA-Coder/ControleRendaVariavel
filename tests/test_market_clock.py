"""O dia civil usado nas regras financeiras é o de São Paulo, não o UTC."""

from datetime import date

from app.core import domain


def test_dia_de_mercado_segue_sao_paulo_mesmo_quando_utc_ja_virou(relogio_sao_paulo_na_virada):
    """No instante fixo, UTC já está em 30/11, mas São Paulo ainda está em 29/11.

    A referência fixa mantém a regressão coberta sem depender do horário em
    que a CI ou a suíte local executa o teste.
    """
    assert relogio_sao_paulo_na_virada.date() == date(2026, 11, 30)
    assert domain.hoje_no_mercado() == date(2026, 11, 29)
