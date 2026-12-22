# Свои модели (Blockbench)

Положите файлы в эту папку, и игра сама подхватит их вместо встроенных.
Форматы: `.glb` / `.gltf` (лучше всего: Blockbench -> File -> Export -> glTF) или `.bbmodel`.

Имена файлов:
medkit, battery, ammo, shells, bottle, fuse, note, keycard, pistol, shotgun, bat, flashlight,
generator, pump, hospital_bed, radio, substation, hydrant,
zombie_walker, zombie_runner, zombie_brute

Уже подключены ваши модели: pistol.bbmodel (Glock 19, лишние части отключены) и hospital_bed.bbmodel (кровать в больнице).

Правила:
- 16 единиц Blockbench = 1 метр. Перед моделью (лицо, ствол, линза) смотрит в сторону -Z (north).
- Предметы: начало координат в центре основания. Оружие и фонарь: в точке хвата рукой, ствол и линза вперёд.
- Зомби: начало координат у ног в центре, рост около 1.9 м (32 единицы = 2 м).
- Для .bbmodel поддерживаются кубы, группы и встроенные PNG-текстуры. Анимации не нужны.
- Необязательно: у pistol/flashlight можно не делать вспышку и линзу, игра обойдётся.
