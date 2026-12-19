extends TileMapLayer

# Вариант 8 в trees.tres окрашен туманом. Исходный вариант вместе
# с отражениями возвращаем при сбросе, не меняя общий ресурс TileSet.
const CORRUPTED := 8
const FLAGS := TileSetAtlasSource.TRANSFORM_FLIP_H | TileSetAtlasSource.TRANSFORM_FLIP_V | TileSetAtlasSource.TRANSFORM_TRANSPOSE

var affected: Dictionary[Vector2i, int] = {}


func set_corruption(cells: Array[Vector2i]) -> void:
	for cell in affected.keys():
		if cell not in cells:
			set_cell(cell, get_cell_source_id(cell), get_cell_atlas_coords(cell), affected[cell])
			affected.erase(cell)
	for cell in cells:
		var source := get_cell_source_id(cell)
		if cell in affected or source == -1:
			continue
		var coords := get_cell_atlas_coords(cell)
		var atlas := tile_set.get_source(source) as TileSetAtlasSource
		if atlas == null or not atlas.has_alternative_tile(coords, CORRUPTED):
			continue
		var original := get_cell_alternative_tile(cell)
		affected[cell] = original
		set_cell(cell, source, coords, CORRUPTED | (original & FLAGS))
