# Third-Party Licenses & Attributions

## 3D Mannequin Model (`flutter_app/assets/models/mannequin.glb`)

The rigged 3D anatomical mannequin (`flutter_app/assets/models/mannequin.glb`) is a derivative work combining the following Creative Commons assets, processed headlessly via `tools/3d_source/prep_zanatomy.py`. Because Z-Anatomy is licensed under CC BY-SA 4.0, the resulting `mannequin.glb` asset is distributed under **CC BY-SA 4.0** (https://creativecommons.org/licenses/by-sa/4.0/).

### 1. Z-Anatomy (Muscular & Core Skeletal Body)
- **Title:** Z-Anatomy — Models of Human Anatomy
- **Authors:** Gauthier Kervyn & Marcin Zielinski
- **Source:** https://github.com/Z-Anatomy/Models-of-human-anatomy
- **License:** Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0) — https://creativecommons.org/licenses/by-sa/4.0/
- **Upstream Attribution:** Derived from **BodyParts3D**, © The Database Center for Life Science (DBCLS), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).
- **Modifications:** Stripped non-musculoskeletal systems (organs, vessels, nerves, lymph, insertions, skull/facial structures), grouped superficial muscles by anatomical name into 22 canonical muscle material slots plus `body_neutral`, trimmed anterior oblique aponeurosis to expose rectus abdominis, decimated for mobile GPU performance, added a 19-bone humanoid rig with region-locked skinning, and authored looping exercise animation clips (`idle`, `squat`, `overhead_press`).

### 2. CharacterZone (Smooth Neutral Mannequin Head)
- **Title:** Male base muscular anatomy
- **Author:** CharacterZone
- **Source:** https://sketchfab.com/3d-models/male-base-muscular-anatomy-0954aa04666d45aab9633009318f7b66
- **License:** Creative Commons Attribution 4.0 International (CC BY 4.0) — https://creativecommons.org/licenses/by/4.0/
- **Modifications:** Extracted, smoothed, and decimated the head mesh to serve as a clean neutral mannequin head on top of the Z-Anatomy body.
