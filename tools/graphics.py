"""CUE HUNTERS graphics pass (used by studio.py pack, idempotent): Future lighting with real shadows, a warm interior
ambient so the roofed hall never goes dark, stronger bloom for the neon, a gentle colour grade and atmosphere.
Phones: Roblox scales Future lighting down on low graphics quality by itself."""
import re

LIGHTING = (
    '<Item class="Lighting" referent="RBX1946"><Properties><string name="Name">Lighting</string>'
    '<token name="Technology">4</token><bool name="GlobalShadows">true</bool>'
    '<float name="ClockTime">14.2</float><float name="Brightness">2.8</float>'
    '<float name="EnvironmentDiffuseScale">0.6</float><float name="EnvironmentSpecularScale">1</float>'
    '<Color3 name="OutdoorAmbient"><R>0.640000</R><G>0.620000</G><B>0.680000</B></Color3>'
    '<Color3 name="Ambient"><R>0.560000</R><G>0.520000</G><B>0.560000</B></Color3>'
    '<float name="ExposureCompensation">0.15</float><float name="ShadowSoftness">0.35</float></Properties>'
)
EFFECTS = {
    "Atmosphere": {"Density": "0.09", "Haze": "0.8", "Glare": "0.25", "Offset": "0.1"},
    "Bloom": {"Intensity": "0.35", "Size": "24", "Threshold": "1.6"},
    "Grade": {"Brightness": "0.02", "Saturation": "0.18", "Contrast": "0.08"},
    "SunRays": {"Intensity": "0.05", "Spread": "0.6"},
}


def apply(x):
    i = x.find('<Item class="Lighting"')
    j = x.find("</Properties>", i) + len("</Properties>")
    x = x[:i] + LIGHTING + x[j:]
    end = x.find('<Item class="SoundService"', i)
    seg = x[i:end]
    for name, props in EFFECTS.items():
        k = seg.find(f'<string name="Name">{name}</string>')
        if k < 0:
            continue
        pe = seg.find("</Properties>", k)
        block = seg[k:pe]
        for p, v in props.items():
            if re.search(f'<float name="{p}">', block):
                block = re.sub(f'<float name="{p}">[^<]*</float>', f'<float name="{p}">{v}</float>', block)
            else:
                block += f'<float name="{p}">{v}</float>'
        seg = seg[:k] + block + seg[pe:]
    return x[:i] + seg + x[end:]
