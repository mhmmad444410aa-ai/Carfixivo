extends RefCounted
const IDS=preload("res://scripts/fleet.gd").IDS
const COLORS=[Color("#e44d50"),Color("#3e83da"),Color("#f4b641"),Color("#35ad82"),Color("#9f68d9"),Color("#e98749"),Color("#ed78a7"),Color("#445365")]
const FINISHES=["Glossy","Matte","Metallic","Pearl"]
static func path() -> String:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--paint-store="): return arg.trim_prefix("--paint-store=")
    return "user://carfixivo_paint.cfg"

static func read(id: String) -> Dictionary:
    var cfg=ConfigFile.new()
    if not id in IDS or cfg.load(path())!=OK: return {}
    var c=int(cfg.get_value(id,"color",-1))
    var f=int(cfg.get_value(id,"finish",-1))
    if c<0 or c>=COLORS.size() or f<0 or f>=FINISHES.size(): return {}
    return {"color":c,"finish":f}

static func save(id: String,c: int,f: int) -> Error:
    if not id in IDS or c<0 or c>=COLORS.size() or f<0 or f>=FINISHES.size(): return ERR_INVALID_PARAMETER
    var cfg=ConfigFile.new()
    var err=cfg.load(path())
    if err!=OK and err!=ERR_FILE_NOT_FOUND: return err
    cfg.set_value(id,"color",c)
    cfg.set_value(id,"finish",f)
    var tmp=path()+".tmp"
    err=cfg.save(tmp)
    if err!=OK: return err
    return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(path()))
