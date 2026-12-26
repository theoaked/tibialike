"""Passos e locomoção das formas. Execute python tools/build_footsteps.py."""
import numpy as np

from build_audio import OUT, env, mode, noise, osc, put, rand, save, t


def tap(x, weight=130):
    # Impacto da sola. A carga principal vem do calcanhar, seguida da ponta.
    body = noise(x, weight * .48, weight * 1.75) * env(x, .001, .03)
    return body + .48 * noise(x, 310, 1290) * env(x, .0008, .012)


def boot(x, weight=130):
    a = tap(x, weight)
    put(a, .062, tap(x, weight * 1.23), .39)
    return a


def grains(a, count, span, lo, hi, level, decay=.006):
    # Estalos de material cedendo. Concentra os grãos no começo do apoio.
    y = t(6 * decay)
    for _ in range(count):
        delay = span * rand(0, 1)**1.45
        pop = noise(y, lo, hi) * env(y, .00035, rand(.4, 1) * decay)
        put(a, delay, pop, level * rand(.32, 1) * (1 - .7 * delay / span))


def build():
    (OUT / "fx").mkdir(parents=True, exist_ok=True)
    x = t(.34)
    a = boot(x, 175) + .64 * noise(x, 730, 3900) * env(x, .0008, .026)
    put(a, .066, noise(x, 960, 5700) * env(x, .005, .034), .30)
    save("step_stone", a, .145)

    a = boot(x, 101) + .98 * mode(x, 174, .044, (1, 1.89, 3.46))
    put(a, .003, mode(x, 258, .032, (1, 2.32, 4.26)), .81)
    put(a, .058, mode(x, 174, .031), .31)
    save("step_wood", a)

    a = boot(x, 111)
    grains(a, 38, .129, 370, 3400, .5)
    save("step_dirt", a)

    a = .44 * boot(x) + noise(x, 1070, 6100) * env(x, .016, .056)
    grains(a, 102, .162, 600, 2500, .18)
    save("step_sand", a)

    a = .62 * boot(x) + .5 * noise(x, 640, 2100) * env(x, .007, .077)
    grains(a, 58, .135, 880, 3600, .29, .013)
    save("step_ash", a)

    a = .82 * boot(x, 96)
    for onset in [0, .052]:
        brush = noise(x, 1360, 4900) * env(x, .007, .04)
        put(a, onset, brush * (1 + .3 * noise(x, 12, 65)), .59)
    grains(a, 38, .155, 2700, 7400, .23)
    save("step_grass", a)

    a = .66 * boot(x)
    grains(a, 68, .21, 810, 5400, .51, .013)
    grains(a, 17, .147, 2900, 7600, .63)
    save("step_leaves", a)

    a = .64 * boot(x, 98) + noise(x, 340, 1160) * env(x, .014, .082)
    grains(a, 82, .15, 1300, 4200, .3, .012)
    put(a, .041, noise(x, 1210, 1480, 4) * env(x, .021, .049), .41)
    save("step_snow", a)

    a = boot(x, 159) + .47 * mode(x, 762, .043, (1, 2.32, 3.73))
    grains(a, 19, .084, 2400, 7900, .63)
    put(a, .05, noise(x, 1800, 4900) * env(x, .008, .043), .25)
    save("step_ice", a, .17)

    a = .69 * boot(x) + noise(x, 450, 3800) * env(x, .004, .058)
    for _ in range(36):
        bubble = osc(rand(210, 1630) * (1.8 - np.exp(-x / .012)))
        put(a, rand(0, .15), bubble * env(x, .001, .015), rand(.12, .61))
    save("step_water", a)

    # O ar empurrado pelas asas e o roçar das penas. Sem voz de pássaro.
    a = noise(x, 72, 410) * env(x, .018, .046)
    for onset in (0, .13):
        swish = noise(x, 370, 1620) * np.exp(-((x - .043) / .026)**2)
        put(a, onset, swish, .76 if onset == 0 else .31)
    grains(a, 32, .12, 1250, 4900, .14, .012)
    save("gait_wings", a)

    for creature, weight, gap in [("bear", 78, .105), ("paws", 165, .076)]:
        a = tap(x, weight)
        put(a, gap, tap(x, weight * 1.24), .66)
        grains(a, 10, .04, 530, 2140, .19)
        if creature == "bear":
            a += .67 * noise(x, 55, 124) * env(x, .008, .09)
        save("gait_" + creature, a)

    a = tap(x, 72) + .78 * noise(x, 63, 155) * env(x, .002, .082)
    grains(a, 31, .17, 420, 3300, .41, .014)
    save("gait_stomp", a, .23)

    a = noise(x, 146, 871) * env(x, .024, .071)
    grains(a, 58, .203, 1350, 6700, .4)
    save("gait_cinders", a)

    a = tap(x, 177)
    for _ in range(6):
        put(a, rand(0, .103), mode(x, rand(470, 1240), .022), .8)
    save("gait_bones", a)

    a = tap(x, 327)
    for s in [.026, .069, .095, .133]:
        put(a, s, tap(x, rand(530, 1280)), rand(.31, .92))
    save("gait_scuttle", a)

    a = tap(x, 115)
    for _ in range(12):
        bubble = osc(rand(236, 462) * (1.5 - np.exp(-x / .034)))
        put(a, rand(0, .13), bubble * env(x, .004, .027), rand(.24, .37))
    save("gait_ooze", a)


if __name__ == "__main__":
    build()
