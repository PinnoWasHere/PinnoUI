-- The sliders whose row shows once their layer is on, each with the worst held frame it may take, and the settings that turn every
-- layer on (lag_drag.lua, registerLayers). A frame without a setting below is left as it is.
return {
    keys = {
        { "tone.alpha", 0.5 },
        { "fade.alpha", 0.5 },
        { "shine.alpha", 0.5 },
        { "slant.alpha", 0.5 },
        { "keyline.alpha", 0.5 },
        { "plate.alpha", 0.5 },
        { "bloom.alpha", 0.5 },
        { "shadow.alpha", 0.5 },
        { "identity.alpha", 0.5 },
        { "texture.kind", "grain" },
        { "identity.kind", "underline" },
        { "border.damageFlash", true },
        { "border.healFlash", true },
        { "mode", "both" },
        { "ghost.on", true },
        { "power.tone.alpha", 0.5 },
        { "power.fade.alpha", 0.5 },
        { "power.shine.alpha", 0.5 },
        { "power.slant.alpha", 0.5 },
        { "power.keyline.alpha", 0.5 },
        { "power.plate.alpha", 0.5 },
        { "power.bloom.alpha", 0.5 },
        { "power.shadow.alpha", 0.5 },
        { "power.identity.alpha", 0.5 },
        { "power.texture.kind", "grain" },
        { "power.identity.kind", "underline" },
        { "power.border.damageFlash", true },
        { "power.border.healFlash", true },
        { "power.mode", "both" },
        { "power.ghost.on", true },
        { "health.mode", "both" },
        { "hatch.alpha", 0.5 },
        { "rail.on", true },
        { "rail.glow.on", true },
        { "rail.glow.alpha", 0.5 },
        { "castBloom.on", true },
        { "castBloom.alpha", 0.5 },
        { "castShadow.on", true },
        { "castShadow.alpha", 0.5 },
        { "castGlow.on", true },
        { "castGlow.alpha", 0.5 },
        { "castEdge.on", true },
        { "castEdge.alpha", 0.5 },
        { "castFault.on", true },
        { "castFault.alpha", 0.5 },
        { "castRim.on", true },
        { "castRim.alpha", 0.5 },
    },
    budget = {
        ["arena / Health / Bloom saturation"] = 530400, -- measured 505100
        ["arena / Health / Bloom softness (px)"] = 693600, -- measured 660500
        ["arena / Health / Bloom spread (px)"] = 634000, -- measured 603800
        ["arena / Health / Grain opacity"] = 521700, -- measured 496800
        ["arena / Health / Heal flash fade (ms)"] = 386200, -- measured 367800
        ["arena / Health / Hit flash fade (ms)"] = 388000, -- measured 369500
        ["arena / Health / Hit flash thickness (px)"] = 385700, -- measured 367300
        ["arena / Health / Class line opacity"] = 575800, -- measured 548300
        ["arena / Health / Class line thickness (px)"] = 547200, -- measured 521100
        ["arena / Health / Offset print X (px)"] = 1084200, -- measured 1032500
        ["arena / Health / Offset print Y (px)"] = 1083000, -- measured 1031400
        ["arena / Health / Shadow X (px)"] = 618600, -- measured 589100
        ["arena / Health / Shadow Y (px)"] = 607300, -- measured 578300
        ["arena / Health / Shadow softness (px)"] = 682500, -- measured 650000
        ["arena / Health / Shadow spread (px)"] = 636000, -- measured 605700
        ["arena / Health / Three colors middle at %"] = 1065300, -- measured 1014500
        ["boss / Cast bar / Bloom softness"] = 1309200, -- measured 1246800
        ["boss / Cast bar / Bloom spread"] = 1358100, -- measured 1293400
        ["boss / Cast bar / Crack size"] = 1167400, -- measured 1111800
        ["boss / Cast bar / Glow size"] = 1225600, -- measured 1167200
        ["boss / Cast bar / Shadow X"] = 1310300, -- measured 1247900
        ["boss / Cast bar / Shadow Y"] = 1304800, -- measured 1242600
        ["boss / Cast bar / Shadow softness"] = 1307700, -- measured 1245400
        ["boss / Cast bar / Shadow spread"] = 1354200, -- measured 1289700
        ["boss / Health / Bloom saturation"] = 867300, -- measured 826000
        ["boss / Health / Bloom softness (px)"] = 1105000, -- measured 1052300
        ["boss / Health / Bloom spread (px)"] = 1088400, -- measured 1036500
        ["boss / Health / Grain opacity"] = 846800, -- measured 806400
        ["boss / Health / Heal flash fade (ms)"] = 578000, -- measured 550400
        ["boss / Health / Hit flash fade (ms)"] = 579100, -- measured 551500
        ["boss / Health / Hit flash thickness (px)"] = 580500, -- measured 552800
        ["boss / Health / Class line opacity"] = 961400, -- measured 915600
        ["boss / Health / Class line thickness (px)"] = 905600, -- measured 862400
        ["boss / Health / Offset print X (px)"] = 1937700, -- measured 1845400
        ["boss / Health / Offset print Y (px)"] = 1934300, -- measured 1842100
        ["boss / Health / Shadow X (px)"] = 1035700, -- measured 986300
        ["boss / Health / Shadow Y (px)"] = 1007500, -- measured 959500
        ["boss / Health / Shadow softness (px)"] = 1099800, -- measured 1047400
        ["boss / Health / Shadow spread (px)"] = 1089400, -- measured 1037500
        ["boss / Health / Three colors middle at %"] = 1898600, -- measured 1808100
        ["focus / Cast bar / Bloom softness"] = 352200, -- measured 335400
        ["focus / Cast bar / Bloom spread"] = 356800, -- measured 339800
        ["focus / Cast bar / Crack size"] = 379100, -- measured 361000
        ["focus / Cast bar / Glow size"] = 332600, -- measured 316700
        ["focus / Cast bar / Shadow X"] = 349900, -- measured 333200
        ["focus / Cast bar / Shadow Y"] = 349500, -- measured 332800
        ["focus / Cast bar / Shadow softness"] = 349400, -- measured 332700
        ["focus / Cast bar / Shadow spread"] = 358200, -- measured 341100
        ["focus / Health / Bloom saturation"] = 189200, -- measured 180100
        ["focus / Health / Bloom softness (px)"] = 294500, -- measured 280400
        ["focus / Health / Bloom spread (px)"] = 231600, -- measured 220500
        ["focus / Health / Grain opacity"] = 186200, -- measured 177300
        ["focus / Health / Heal flash fade (ms)"] = 130600, -- measured 124300
        ["focus / Health / Hit flash fade (ms)"] = 132100, -- measured 125800
        ["focus / Health / Hit flash thickness (px)"] = 130800, -- measured 124500
        ["focus / Health / Class line opacity"] = 207400, -- measured 197500
        ["focus / Health / Class line thickness (px)"] = 195500, -- measured 186100
        ["focus / Health / Offset print X (px)"] = 469200, -- measured 446800
        ["focus / Health / Offset print Y (px)"] = 468200, -- measured 445900
        ["focus / Health / Shadow X (px)"] = 226200, -- measured 215400
        ["focus / Health / Shadow Y (px)"] = 219500, -- measured 209000
        ["focus / Health / Shadow softness (px)"] = 288900, -- measured 275100
        ["focus / Health / Shadow spread (px)"] = 230700, -- measured 219700
        ["focus / Health / Three colors middle at %"] = 461200, -- measured 439200
        ["focustarget / Health / Bloom saturation"] = 173000, -- measured 164700
        ["focustarget / Health / Bloom softness (px)"] = 268400, -- measured 255600
        ["focustarget / Health / Bloom spread (px)"] = 218000, -- measured 207600
        ["focustarget / Health / Grain opacity"] = 169100, -- measured 161000
        ["focustarget / Health / Class line opacity"] = 196600, -- measured 187200
        ["focustarget / Health / Class line thickness (px)"] = 186100, -- measured 177200
        ["focustarget / Health / Offset print X (px)"] = 350100, -- measured 333400
        ["focustarget / Health / Offset print Y (px)"] = 349500, -- measured 332800
        ["focustarget / Health / Shadow X (px)"] = 204400, -- measured 194600
        ["focustarget / Health / Shadow Y (px)"] = 198500, -- measured 189000
        ["focustarget / Health / Shadow softness (px)"] = 266600, -- measured 253900
        ["focustarget / Health / Shadow spread (px)"] = 216800, -- measured 206400
        ["focustarget / Health / Three colors middle at %"] = 340900, -- measured 324600
        ["pet / Health / Bloom saturation"] = 185600, -- measured 176700
        ["pet / Health / Bloom softness (px)"] = 281300, -- measured 267900
        ["pet / Health / Bloom spread (px)"] = 229400, -- measured 218400
        ["pet / Health / Grain opacity"] = 181100, -- measured 172400
        ["pet / Health / Heal flash fade (ms)"] = 127300, -- measured 121200
        ["pet / Health / Hit flash fade (ms)"] = 127700, -- measured 121600
        ["pet / Health / Hit flash thickness (px)"] = 127800, -- measured 121700
        ["pet / Health / Class line opacity"] = 209000, -- measured 199000
        ["pet / Health / Class line thickness (px)"] = 198700, -- measured 189200
        ["pet / Health / Offset print X (px)"] = 369900, -- measured 352200
        ["pet / Health / Offset print Y (px)"] = 369400, -- measured 351800
        ["pet / Health / Shadow X (px)"] = 221700, -- measured 211100
        ["pet / Health / Shadow Y (px)"] = 214900, -- measured 204600
        ["pet / Health / Shadow softness (px)"] = 281200, -- measured 267800
        ["pet / Health / Shadow spread (px)"] = 229500, -- measured 218500
        ["pet / Health / Three colors middle at %"] = 360500, -- measured 343300
        ["plates / Class points / Plate diagonal line spacing (px)"] = 14900, -- measured 14100
        ["plates / Combo points / Plate diagonal line spacing (px)"] = 15100, -- measured 14300
        ["player / Appearance / Bloom saturation"] = 354300, -- measured 337400
        ["player / Appearance / Bloom softness (px)"] = 462200, -- measured 440100
        ["player / Appearance / Bloom spread (px)"] = 395700, -- measured 376800
        ["player / Appearance / Dots spacing (px)"] = 444000, -- measured 422800
        ["player / Appearance / Grain opacity"] = 350500, -- measured 333800
        ["player / Appearance / Class line opacity"] = 373800, -- measured 356000
        ["player / Appearance / Class line thickness (px)"] = 361100, -- measured 343900
        ["player / Appearance / Power bloom saturation"] = 350100, -- measured 333400
        ["player / Appearance / Power bloom softness (px)"] = 373500, -- measured 355700
        ["player / Appearance / Power bloom spread (px)"] = 382900, -- measured 364600
        ["player / Appearance / Power end line size (px)"] = 345400, -- measured 328900
        ["player / Appearance / Power grain opacity"] = 346300, -- measured 329800
        ["player / Appearance / Power offset print X (px)"] = 356300, -- measured 339300
        ["player / Appearance / Power offset print Y (px)"] = 356000, -- measured 339000
        ["player / Appearance / Power outer line size (px)"] = 421800, -- measured 401700
        ["player / Appearance / Power shadow X (px)"] = 372700, -- measured 354900
        ["player / Appearance / Power shadow Y (px)"] = 364700, -- measured 347300
        ["player / Appearance / Power shadow softness (px)"] = 372400, -- measured 354600
        ["player / Appearance / Power shadow spread (px)"] = 383400, -- measured 365100
        ["player / Appearance / Power shine distance from the top (px)"] = 345800, -- measured 329300
        ["player / Appearance / Power shine size (px)"] = 412000, -- measured 392300
        ["player / Appearance / Rail glow size (px)"] = 436300, -- measured 415500
        ["player / Appearance / Rail glow softness"] = 428100, -- measured 407700
        ["player / Appearance / Shadow X (px)"] = 389500, -- measured 370900
        ["player / Appearance / Shadow Y (px)"] = 382800, -- measured 364500
        ["player / Appearance / Shadow softness (px)"] = 461300, -- measured 439300
        ["player / Appearance / Shadow spread (px)"] = 394400, -- measured 375600
        ["player / Appearance / Spent power dots width (px)"] = 345800, -- measured 329300
        ["player / Appearance / Three colors middle at %"] = 446200, -- measured 424900
        ["player / Cast bar / Bloom softness"] = 424100, -- measured 403900
        ["player / Cast bar / Bloom spread"] = 430800, -- measured 410200
        ["player / Cast bar / Crack size"] = 446700, -- measured 425400
        ["player / Cast bar / Glow size"] = 401400, -- measured 382200
        ["player / Cast bar / Shadow X"] = 425800, -- measured 405500
        ["player / Cast bar / Shadow Y"] = 423200, -- measured 403000
        ["player / Cast bar / Shadow softness"] = 422300, -- measured 402100
        ["player / Cast bar / Shadow spread"] = 429300, -- measured 408800
        ["target / Appearance / Bloom saturation"] = 351000, -- measured 334200
        ["target / Appearance / Bloom softness (px)"] = 458200, -- measured 436300
        ["target / Appearance / Bloom spread (px)"] = 391500, -- measured 372800
        ["target / Appearance / Dots spacing (px)"] = 444400, -- measured 423200
        ["target / Appearance / Grain opacity"] = 346800, -- measured 330200
        ["target / Appearance / Class line opacity"] = 368300, -- measured 350700
        ["target / Appearance / Class line thickness (px)"] = 356900, -- measured 339900
        ["target / Appearance / Power bloom saturation"] = 346100, -- measured 329600
        ["target / Appearance / Power bloom softness (px)"] = 368900, -- measured 351300
        ["target / Appearance / Power bloom spread (px)"] = 379100, -- measured 361000
        ["target / Appearance / Power end line size (px)"] = 341600, -- measured 325300
        ["target / Appearance / Power grain opacity"] = 343000, -- measured 326600
        ["target / Appearance / Power offset print X (px)"] = 352100, -- measured 335300
        ["target / Appearance / Power offset print Y (px)"] = 351200, -- measured 334400
        ["target / Appearance / Power outer line size (px)"] = 417600, -- measured 397700
        ["target / Appearance / Power shadow X (px)"] = 369400, -- measured 351800
        ["target / Appearance / Power shadow Y (px)"] = 360000, -- measured 342800
        ["target / Appearance / Power shadow softness (px)"] = 369800, -- measured 352100
        ["target / Appearance / Power shadow spread (px)"] = 380500, -- measured 362300
        ["target / Appearance / Power shine distance from the top (px)"] = 342000, -- measured 325700
        ["target / Appearance / Power shine size (px)"] = 408500, -- measured 389000
        ["target / Appearance / Rail glow size (px)"] = 435500, -- measured 414700
        ["target / Appearance / Rail glow softness"] = 427000, -- measured 406600
        ["target / Appearance / Shadow X (px)"] = 385900, -- measured 367500
        ["target / Appearance / Shadow Y (px)"] = 381900, -- measured 363700
        ["target / Appearance / Shadow softness (px)"] = 459000, -- measured 437100
        ["target / Appearance / Shadow spread (px)"] = 392300, -- measured 373600
        ["target / Appearance / Spent power dots width (px)"] = 342500, -- measured 326100
        ["target / Appearance / Three colors middle at %"] = 447300, -- measured 426000
        ["target / Cast bar / Bloom softness"] = 320200, -- measured 304900
        ["target / Cast bar / Bloom spread"] = 325100, -- measured 309600
        ["target / Cast bar / Crack size"] = 342600, -- measured 326200
        ["target / Cast bar / Glow size"] = 297400, -- measured 283200
        ["target / Cast bar / Shadow X"] = 320400, -- measured 305100
        ["target / Cast bar / Shadow Y"] = 318900, -- measured 303700
        ["target / Cast bar / Shadow softness"] = 317100, -- measured 302000
        ["target / Cast bar / Shadow spread"] = 326200, -- measured 310600
        ["target / Combo points / Diagonal line spacing (px)"] = 303600, -- measured 289100
        ["targettarget / Health / Bloom saturation"] = 172200, -- measured 164000
        ["targettarget / Health / Bloom softness (px)"] = 267900, -- measured 255100
        ["targettarget / Health / Bloom spread (px)"] = 224200, -- measured 213500
        ["targettarget / Health / Grain opacity"] = 169300, -- measured 161200
        ["targettarget / Health / Class line opacity"] = 196100, -- measured 186700
        ["targettarget / Health / Class line thickness (px)"] = 185500, -- measured 176600
        ["targettarget / Health / Offset print X (px)"] = 359800, -- measured 342600
        ["targettarget / Health / Offset print Y (px)"] = 356800, -- measured 339800
        ["targettarget / Health / Shadow X (px)"] = 205100, -- measured 195300
        ["targettarget / Health / Shadow Y (px)"] = 196800, -- measured 187400
        ["targettarget / Health / Shadow softness (px)"] = 266700, -- measured 254000
        ["targettarget / Health / Shadow spread (px)"] = 222500, -- measured 211900
        ["targettarget / Health / Three colors middle at %"] = 339200, -- measured 323000
    },

    -- Where retail takes under half the work of Forever.
    retail = {
        ["arena / Health / Bloom saturation"] = 239600, -- measured 228100
        ["arena / Health / Bloom softness (px)"] = 345900, -- measured 329400
        ["arena / Health / Bloom spread (px)"] = 282800, -- measured 269300
        ["arena / Health / Grain opacity"] = 234200, -- measured 223000
        ["arena / Health / Heal flash fade (ms)"] = 178400, -- measured 169900
        ["arena / Health / Hit flash fade (ms)"] = 178700, -- measured 170100
        ["arena / Health / Hit flash thickness (px)"] = 179000, -- measured 170400
        ["arena / Health / Class line opacity"] = 257400, -- measured 245100
        ["arena / Health / Class line thickness (px)"] = 245400, -- measured 233700
        ["arena / Health / Offset print X (px)"] = 480600, -- measured 457700
        ["arena / Health / Offset print Y (px)"] = 480400, -- measured 457500
        ["arena / Health / Shadow X (px)"] = 275400, -- measured 262200
        ["arena / Health / Shadow Y (px)"] = 270600, -- measured 257700
        ["arena / Health / Shadow softness (px)"] = 341600, -- measured 325300
        ["arena / Health / Shadow spread (px)"] = 281700, -- measured 268200
        ["arena / Health / Three colors middle at %"] = 471400, -- measured 448900
    },
}
