// Written by `tool/build_example_set.dart`.

part of 'example_set.dart';

const List<ExampleDocument> _documents = <ExampleDocument>[
  (
    'hologram',
    'showcase',
    r'''
{
  "schemaVersion": 3,
  "revision": 1,
  "anchor": {
    "world": "world",
    "position": [
      0.5,
      73,
      6.5
    ]
  },
  "pages": [
    {
      "id": "mixed",
      "lines": [
        "&6&lGloss mixed displays",
        {
          "item": {
            "type": "item",
            "item": "minecraft:diamond"
          },
          "scale": 0.6
        },
        "&fText and item in authored order",
        {
          "block": "minecraft:amethyst_block",
          "scale": 0.6
        }
      ]
    },
    {
      "id": "page-two",
      "lines": [
        "&a&lSecond page",
        "&fViewer-specific page navigation",
        "&7Click again to return"
      ]
    }
  ],
  "style": {
    "billboard": "center",
    "shadow": false,
    "seeThrough": false,
    "scaleX": 1.5,
    "scaleY": 1.5,
    "scaleZ": 1.5
  },
  "box": {
    "enabled": true,
    "padding": 6,
    "borderWidth": 1,
    "backgroundArgb": "#D020262B",
    "borderArgb": "#FFB8C1C8"
  },
  "actions": [
    {
      "type": "navigate",
      "mode": "page",
      "target": "next"
    }
  ],
  "hitbox": {
    "width": 3,
    "height": 3
  },
  "show": true
}''',
  ),
  (
    'hologram',
    'particles',
    r'''
{
  "schemaVersion": 3,
  "revision": 1,
  "anchor": {
    "world": "world",
    "position": [
      -6,
      73,
      6
    ]
  },
  "lines": [
    "&6&lParticle layers",
    "&f<particles:word>GLOSS</particles>",
    "&7Measured text outline"
  ],
  "style": {
    "billboard": "center",
    "shadow": false,
    "seeThrough": false,
    "scaleX": 1.5,
    "scaleY": 1.5,
    "scaleZ": 1.5
  },
  "particleLayers": [
    {
      "id": "frame",
      "target": {
        "scope": "projection"
      },
      "geometry": {
        "type": "outline",
        "padding": 0.2,
        "spacing": 0.1
      },
      "placement": {
        "layer": "behind",
        "depth": 0.04
      },
      "particle": {
        "key": "minecraft:dust",
        "color": "#E9B949",
        "size": 0.6
      },
      "emission": {
        "pattern": "steady",
        "intervalTicks": 5
      }
    },
    {
      "id": "letters",
      "target": {
        "scope": "span",
        "name": "word"
      },
      "geometry": {
        "type": "glyphOutline",
        "spacing": 0.05
      },
      "placement": {
        "layer": "front",
        "depth": 0.05
      },
      "particle": {
        "key": "minecraft:dust",
        "color": "#50D6D6",
        "size": 0.4
      },
      "emission": {
        "pattern": "steady",
        "intervalTicks": 10
      }
    }
  ],
  "show": true
}''',
  ),
  (
    'marker',
    'garden',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "show": true,
  "anchor": {
    "world": "world",
    "x": 6,
    "y": 71,
    "z": 8
  },
  "label": "&6Garden destination",
  "icon": {
    "type": "item",
    "item": "minecraft:compass"
  },
  "color": "#E9B949",
  "beam": {
    "enabled": true,
    "height": 10,
    "width": 0.2,
    "material": "minecraft:yellow_stained_glass"
  },
  "edge": {
    "enabled": true,
    "margin": 0.8,
    "arrow": "&f>"
  },
  "trail": {
    "enabled": true,
    "particle": "minecraft:dust",
    "spacing": 0.5,
    "maxPoints": 32,
    "color": "#E9B949"
  },
  "waypoint": true
}''',
  ),
  (
    'scoreboard',
    'showcase',
    r'''
{
  "schemaVersion": 2,
  "revision": 1,
  "show": true,
  "select": {
    "priority": 100,
    "when": true
  },
  "presentation": {
    "title": "&6&lGloss showcase",
    "lines": [
      "&fViewer: {{ viewer.name }}",
      "&7Online: {{ server.online }}",
      "&aHealth: {{ player.health }}",
      "&f|animation.scanner|"
    ],
    "hideNumbers": true
  },
  "variants": []
}''',
  ),
  (
    'surface',
    'actionbar',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "surface": "actionbar",
  "show": true,
  "select": {
    "priority": 100,
    "when": true
  },
  "presentation": {
    "text": "&6Gloss &f| &7Welcome, {{ viewer.name }}",
    "priority": "ambient",
    "ttlTicks": 40
  },
  "variants": []
}''',
  ),
  (
    'surface',
    'bossbar',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "surface": "bossbar",
  "show": true,
  "select": {
    "priority": 100,
    "when": true
  },
  "presentation": {
    "title": "&6Progress &f{{ player.health }}/20",
    "progress": "player.health / 20",
    "color": "yellow",
    "style": "segmented_10"
  },
  "variants": []
}''',
  ),
  (
    'surface',
    'title',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "surface": "title",
  "show": true,
  "select": {
    "priority": 100,
    "when": true
  },
  "presentation": {
    "title": "&6Gloss surfaces",
    "subtitle": "&fAction bar, boss bar and title",
    "trigger": "select",
    "stayTicks": 80,
    "fadeInTicks": 10,
    "fadeOutTicks": 10
  },
  "variants": []
}''',
  ),
  (
    'bubbleStyle',
    'default',
    r'''
{
  "show": true,
  "schemaVersion": 5,
  "revision": 1,
  "prefix": "&7",
  "offset": [
    0,
    1.2,
    0
  ],
  "wordWrapChars": 32,
  "maxAliveMs": 5000,
  "followPlayer": true,
  "hideOwn": true,
  "motion": {
    "translation": {
      "x": "0",
      "y": "10 * pow(clamp((ageMs - lifetimeMs + 2000) / 2000, 0, 1), 16)",
      "z": "0"
    },
    "scale": {
      "x": "1",
      "y": "1",
      "z": "1"
    },
    "rotation": {
      "x": "0",
      "y": "0",
      "z": "0"
    },
    "opacity": "1"
  },
  "shimmer": {
    "spawn": true,
    "flyAway": true,
    "color": "#ffffff",
    "width": 3,
    "durationMs": 700,
    "spawnDelayMs": 400,
    "flyAwayLeadMs": 700
  },
  "particleLayers": [],
  "style": {
    "billboard": "center",
    "seeThrough": true,
    "scaleX": 1.0,
    "scaleY": 1.0,
    "scaleZ": 1.0
  },
  "box": {
    "enabled": false,
    "padding": 4,
    "borderWidth": 1,
    "backgroundArgb": "#B31B1B22",
    "borderArgb": "#FFAAAAAA"
  },
  "stackDistance": 0.26,
  "blacklistWorlds": [],
  "maxPerSender": 4,
  "format": "{message}"
}''',
  ),
  (
    'connections',
    'connections',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "show": true,
  "join": {
    "enabled": true,
    "presentation": {
      "text": "&a+ {{ subject.name }} &7entered the garden"
    },
    "variants": []
  },
  "leave": {
    "enabled": true,
    "presentation": {
      "text": "&c- {{ subject.name }} &7left the garden"
    },
    "variants": []
  }
}''',
  ),
  (
    'damageIndicators',
    'default',
    r'''
{
  "show": true,
  "schemaVersion": 4,
  "revision": 1,
  "limits": {
    "maxPerSecond": 40,
    "lifetimeMs": 3000,
    "minimumDelta": 0.009,
    "decimals": 0,
    "viewRange": 48,
    "debounceMs": 150
  },
  "damage": {
    "when": "true",
    "presentation": {
      "format": "&c-{amount} &7{cause}",
      "offset": [
        0.0,
        0.7,
        0.0
      ],
      "motion": {
        "horizontalSpeed": 0.8,
        "verticalSpeed": 1.3,
        "verticalAcceleration": -0.93,
        "spinDegreesPerSecond": 0.0
      },
      "transform": {
        "startScale": 1.0,
        "endScale": 0.82,
        "fadeStartFraction": 0.68
      },
      "particleLayers": [],
      "style": {
        "billboard": "center",
        "seeThrough": true,
        "scaleX": 1.0,
        "scaleY": 1.0,
        "scaleZ": 1.0
      },
      "box": {
        "enabled": false,
        "padding": 4,
        "borderWidth": 1,
        "backgroundArgb": "#B31B1B22",
        "borderArgb": "#FFAAAAAA"
      }
    },
    "variants": []
  },
  "healing": {
    "when": "true",
    "presentation": {
      "format": "&a+{amount} &7{target}",
      "offset": [
        0.0,
        -0.1,
        0.0
      ],
      "motion": {
        "horizontalSpeed": 0.45,
        "verticalSpeed": 0.65,
        "verticalAcceleration": 0.05,
        "spinDegreesPerSecond": 0.0
      },
      "transform": {
        "startScale": 1.0,
        "endScale": 1.1,
        "fadeStartFraction": 0.62
      },
      "particleLayers": [],
      "style": {
        "billboard": "center",
        "seeThrough": true,
        "scaleX": 1.0,
        "scaleY": 1.0,
        "scaleZ": 1.0
      },
      "box": {
        "enabled": false,
        "padding": 4,
        "borderWidth": 1,
        "backgroundArgb": "#B31B1B22",
        "borderArgb": "#FFAAAAAA"
      }
    },
    "variants": []
  },
  "audience": {
    "when": "hasPermission('viewer', 'gloss.indicators.show')"
  }
}''',
  ),
  (
    'entityOverlays',
    'default',
    r'''
{
  "schemaVersion": 2,
  "revision": 1,
  "enabled": true,
  "range": 16.0,
  "updateIntervalTicks": 5,
  "maxEntitiesPerViewer": 16,
  "maxActiveOverlays": 1024,
  "includePlayers": false,
  "verticalOffset": 0.35,
  "healthSegments": 10,
  "hitHighlightMs": 750,
  "blacklistWorlds": [],
  "excludedEntityTypes": [
    "ARMOR_STAND"
  ],
  "show": true,
  "lines": [
    {
      "id": "name",
      "type": "text",
      "text": "&f{name}",
      "show": "entity.named"
    },
    {
      "id": "health",
      "type": "text",
      "text": "{bar} &f{health}&7/{max_health}",
      "show": true
    },
    {
      "id": "stack",
      "type": "text",
      "text": "&7x{count}",
      "show": "entity.stackCount > 1"
    },
    {
      "id": "damage",
      "type": "text",
      "text": "&c-{damage}",
      "show": "entity.damaged"
    },
    {
      "id": "insight",
      "type": "insight",
      "text": "{insight}",
      "show": true
    },
    {
      "id": "stats",
      "type": "text",
      "text": "&7ATK &f{attack} &8| &7ARM &f{armor}",
      "show": true
    }
  ],
  "style": {
    "billboard": "center",
    "shadow": false,
    "seeThrough": false,
    "textAlignment": "center",
    "backgroundArgb": "#00000000",
    "textOpacity": 255,
    "lineWidth": 16384,
    "viewRange": 1.0,
    "shadowRadius": 0.0,
    "shadowStrength": 0.0,
    "cullingWidth": 0.0,
    "cullingHeight": 0.0,
    "scaleX": 0.75,
    "scaleY": 0.75,
    "scaleZ": 0.75
  },
  "box": {
    "enabled": false,
    "padding": 4,
    "borderWidth": 1,
    "backgroundArgb": "#B31B1B22",
    "borderArgb": "#FFAAAAAA"
  },
  "particleLayers": [],
  "variants": []
}''',
  ),
  (
    'motd',
    'motd',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "entries": [
    {
      "lines": [
        "&6&lGloss garden",
        "&fDisplays, menus and chat"
      ],
      "sample": [
        "&aGarden studio",
        "&7Native client showcase"
      ],
      "online": "{{ server.online }}",
      "max": "20"
    }
  ],
  "links": [
    {
      "type": "website",
      "url": "https://volmitsoftware.com"
    },
    {
      "label": "Garden guide",
      "url": "https://example.com/guide"
    }
  ]
}''',
  ),
  (
    'names',
    'names',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "materials": {
    "jack_o_lantern": "Jack o'Lantern",
    "diamond": "Garden Gem"
  },
  "entities": {
    "pig": "Garden Pig"
  },
  "worlds": {},
  "gameModes": {},
  "dimensions": {
    "overworld": "Overworld",
    "the_nether": "The Nether",
    "the_end": "The End"
  },
  "damageCauses": {
    "custom": "Garden Impact"
  },
  "effects": {},
  "groups": {}
}''',
  ),
  (
    'nameplate',
    'identity',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "show": false,
  "select": {
    "priority": 20,
    "when": "true",
    "permission": ""
  },
  "presentation": {
    "lines": [
      {
        "text": "&aGarden visitor",
        "show": "true"
      },
      {
        "text": "&f{{ subject.name }}",
        "show": "true"
      }
    ],
    "offset": 0.3,
    "hideSneaking": true,
    "relations": [
      {
        "when": "hasPermission('subject', 'server.staff')",
        "color": "&c"
      }
    ]
  },
  "variants": [
    {
      "id": "staff",
      "priority": 10,
      "when": "true",
      "permission": "gloss.demo.staff",
      "presentation": {
        "lines": [
          {
            "text": "&cGarden staff",
            "show": "true"
          },
          {
            "text": "&f{{ subject.name }}",
            "show": "true"
          }
        ],
        "offset": 0.35,
        "hideSneaking": true
      }
    }
  ]
}''',
  ),
  (
    'nametag',
    'default',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "show": true,
  "select": {
    "priority": 0,
    "when": "true",
    "permission": "gloss.nametag.default"
  },
  "presentation": {
    "prefix": "&7[{{ subject.group }}] ",
    "suffix": "",
    "color": "white",
    "nameTagVisibility": "always",
    "collision": "always"
  },
  "variants": [
    {
      "id": "staff",
      "priority": 10,
      "when": "true",
      "presentation": {
        "prefix": "&c[Staff] ",
        "suffix": " &c*",
        "color": "red",
        "nameTagVisibility": "always",
        "collision": "never"
      },
      "permission": "gloss.nametag.staff"
    }
  ]
}''',
  ),
  (
    'nametag',
    'identity',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "show": true,
  "select": {
    "priority": 20,
    "when": "true",
    "permission": ""
  },
  "presentation": {
    "prefix": "&a[Garden] ",
    "suffix": "",
    "color": "green",
    "nameTagVisibility": "always",
    "collision": "always"
  },
  "variants": [
    {
      "id": "staff",
      "priority": 10,
      "when": "true",
      "permission": "gloss.demo.staff",
      "presentation": {
        "prefix": "&c[Staff] ",
        "suffix": " &c*",
        "color": "red",
        "nameTagVisibility": "always",
        "collision": "never"
      }
    }
  ]
}''',
  ),
  (
    'inventory',
    'showcase',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "show": true,
  "title": "&8Gloss inventory",
  "resolution": "9x3",
  "mask": [
    "#########",
    "#.......#",
    "#<##X##>#"
  ],
  "keys": {
    "#": {
      "type": "decoration",
      "icon": {
        "type": "item",
        "item": "minecraft:gray_stained_glass_pane",
        "name": " "
      }
    },
    "<": {
      "type": "button",
      "icon": {
        "type": "item",
        "item": "minecraft:arrow",
        "name": "&7Previous"
      },
      "actions": [
        {
          "type": "navigate",
          "mode": "page",
          "target": "prev"
        }
      ]
    },
    ">": {
      "type": "button",
      "icon": {
        "type": "item",
        "item": "minecraft:arrow",
        "name": "&7Next"
      },
      "actions": [
        {
          "type": "navigate",
          "mode": "page",
          "target": "next"
        }
      ]
    },
    "X": {
      "type": "button",
      "icon": {
        "type": "item",
        "item": "minecraft:barrier",
        "name": "&cClose"
      },
      "actions": [
        {
          "type": "close"
        }
      ]
    }
  },
  "slots": {
    "10": {
      "type": "button",
      "icon": {
        "type": "item",
        "item": "minecraft:diamond_sword",
        "name": "&bSword",
        "lore": [
          "&7Hover to inspect",
          "&7Click to select"
        ]
      },
      "actions": [
        {
          "type": "message",
          "message": "&aSword selected."
        }
      ]
    }
  },
  "closeOnTeleport": true,
  "variants": []
}''',
  ),
  (
    'menu',
    'showcase',
    r'''
{
  "offset": [
    0,
    1.6,
    3
  ],
  "lockPosition": true,
  "followPlayer": false,
  "components": [
    {
      "id": "heading",
      "offset": [
        0,
        0.7,
        0
      ],
      "data": {
        "type": "decoration",
        "icon": {
          "type": "text",
          "text": "&6&lPersonal menu",
          "style": {
            "scaleX": 0.65,
            "scaleY": 0.65,
            "scaleZ": 0.65
          }
        }
      }
    },
    {
      "id": "button",
      "offset": [
        -0.8,
        0.2,
        0
      ],
      "data": {
        "type": "button",
        "icon": {
          "type": "text",
          "text": "&aConfirm",
          "style": {
            "scaleX": 0.65,
            "scaleY": 0.65,
            "scaleZ": 0.65
          }
        },
        "highlightModifier": 0.15,
        "hoverDurationTicks": 8,
        "tooltip": {
          "delayTicks": 6,
          "lines": [
            "&fClick to show confirmation"
          ]
        },
        "actions": [
          {
            "type": "message",
            "message": "&aSelection confirmed."
          }
        ]
      }
    },
    {
      "id": "toggle",
      "offset": [
        0.8,
        0.2,
        0
      ],
      "data": {
        "type": "toggle",
        "condition": "false",
        "expectedValue": "true",
        "falseIcon": {
          "type": "text",
          "text": "&7Sound: off",
          "style": {
            "scaleX": 0.65,
            "scaleY": 0.65,
            "scaleZ": 0.65
          }
        },
        "trueIcon": {
          "type": "text",
          "text": "&aSound: on",
          "style": {
            "scaleX": 0.65,
            "scaleY": 0.65,
            "scaleZ": 0.65
          }
        },
        "trueActions": [
          {
            "type": "sound",
            "sound": "ui.button.click",
            "source": "master",
            "volume": 1,
            "pitch": 1
          }
        ],
        "falseActions": []
      }
    },
    {
      "id": "slider",
      "offset": [
        0,
        -0.3,
        0
      ],
      "data": {
        "type": "slider",
        "var": "quantity",
        "min": 1,
        "max": 5,
        "step": 1,
        "width": 2,
        "label": "&fQuantity: {{ session.quantity }}",
        "style": {
          "scaleX": 0.65,
          "scaleY": 0.65,
          "scaleZ": 0.65
        }
      }
    },
    {
      "id": "field",
      "offset": [
        0,
        -0.8,
        0
      ],
      "data": {
        "type": "field",
        "var": "label",
        "prompt": "chat",
        "label": "&fLabel: {{ session.label }}",
        "initial": "Sample",
        "style": {
          "scaleX": 0.65,
          "scaleY": 0.65,
          "scaleZ": 0.65
        }
      }
    }
  ],
  "vars": {
    "quantity": "1",
    "label": "'Sample'"
  }
}''',
  ),
  (
    'menu',
    'catalog',
    r'''
{
  "offset": [
    0,
    1.6,
    3
  ],
  "lockPosition": true,
  "components": [
    {
      "id": "heading",
      "offset": [
        0,
        0.8,
        0
      ],
      "data": {
        "type": "decoration",
        "icon": {
          "type": "text",
          "text": "&6&lMenu catalog"
        }
      }
    },
    {
      "id": "tabs",
      "offset": [
        -0.5,
        0.35,
        0
      ],
      "data": {
        "type": "tabs",
        "var": "category",
        "spacing": 1,
        "tabs": [
          {
            "id": "tools",
            "label": "&aTools"
          },
          {
            "id": "blocks",
            "label": "&fBlocks"
          }
        ]
      }
    },
    {
      "id": "list",
      "offset": [
        -1,
        -0.15,
        0
      ],
      "show": "session.category == 'tools'",
      "data": {
        "type": "list",
        "var": "entry",
        "source": "['Sword','Pickaxe','Bow']",
        "pageSize": 3,
        "flow": {
          "columns": 3,
          "spacingX": 1,
          "spacingY": 0.5
        },
        "template": {
          "type": "button",
          "icon": {
            "type": "text",
            "text": "&f{{ entry }}"
          },
          "actions": [
            {
              "type": "message",
              "message": "&aSelected {{ entry }}"
            }
          ]
        }
      }
    },
    {
      "id": "blocks",
      "offset": [
        0,
        -0.6,
        0
      ],
      "show": "session.category == 'blocks'",
      "data": {
        "type": "decoration",
        "icon": {
          "type": "item",
          "item": "minecraft:amethyst_block"
        }
      }
    }
  ],
  "vars": {
    "category": "'tools'"
  }
}''',
  ),
  (
    'menu',
    'book-reading',
    r'''
{
  "offset": [
    0,
    1.6,
    3
  ],
  "lockPosition": true,
  "components": [
    {
      "id": "action",
      "offset": [
        0,
        0.2,
        0
      ],
      "data": {
        "type": "button",
        "icon": {
          "type": "text",
          "text": "&6Read the guide",
          "style": {
            "scaleX": 0.8,
            "scaleY": 0.8,
            "scaleZ": 0.8
          }
        },
        "actions": [
          {
            "type": "book",
            "title": "Garden guide",
            "author": "Gloss",
            "pages": [
              "&6Garden guide\n\n&0Read a written book from a menu action.",
              "&0The next page completes the guide."
            ]
          }
        ]
      }
    }
  ]
}''',
  ),
  (
    'menu',
    'panel-showcase',
    r'''
{
  "offset": [
    0,
    0,
    0
  ],
  "lockPosition": true,
  "vars": {
    "quantity": "1"
  },
  "components": [
    {
      "id": "heading",
      "offset": [
        0,
        0.7,
        0
      ],
      "data": {
        "type": "decoration",
        "icon": {
          "type": "text",
          "text": "&6&lGarden kiosk"
        }
      }
    },
    {
      "id": "order",
      "offset": [
        0,
        0,
        0
      ],
      "data": {
        "type": "button",
        "icon": {
          "type": "text",
          "text": "&aPrepare order",
          "style": {
            "scaleX": 0.8,
            "scaleY": 0.8,
            "scaleZ": 0.8
          }
        },
        "actions": [
          {
            "type": "if",
            "when": "session.quantity > 0",
            "then": [
              {
                "type": "message",
                "message": "&ePreparing order"
              },
              {
                "type": "delay",
                "ticks": 20
              },
              {
                "type": "message",
                "message": "&aOrder ready"
              }
            ],
            "else": [
              {
                "type": "message",
                "message": "&cChoose quantity"
              }
            ]
          },
          {
            "type": "repeat",
            "times": 2,
            "everyTicks": 20,
            "steps": [
              {
                "type": "particle",
                "particle": "minecraft:end_rod",
                "count": 12,
                "offset": 0.4,
                "at": "viewer"
              }
            ]
          }
        ]
      }
    }
  ]
}''',
  ),
  (
    'menu',
    'prompt-anvil',
    r'''
{
  "offset": [
    0,
    1.6,
    3
  ],
  "lockPosition": true,
  "components": [
    {
      "id": "action",
      "offset": [
        0,
        0.2,
        0
      ],
      "data": {
        "type": "button",
        "icon": {
          "type": "text",
          "text": "&6Name the garden",
          "style": {
            "scaleX": 0.8,
            "scaleY": 0.8,
            "scaleZ": 0.8
          }
        },
        "actions": [
          {
            "type": "prompt",
            "kind": "anvil",
            "label": "Garden name",
            "initial": "Garden",
            "var": "answer",
            "then": [
              {
                "type": "message",
                "message": "&aSaved {{ input.value }}"
              }
            ]
          }
        ]
      }
    }
  ]
}''',
  ),
  (
    'menu',
    'prompt-chat',
    r'''
{
  "offset": [
    0,
    1.6,
    3
  ],
  "lockPosition": true,
  "components": [
    {
      "id": "action",
      "offset": [
        0,
        0.2,
        0
      ],
      "data": {
        "type": "button",
        "icon": {
          "type": "text",
          "text": "&6Name the garden",
          "style": {
            "scaleX": 0.8,
            "scaleY": 0.8,
            "scaleZ": 0.8
          }
        },
        "actions": [
          {
            "type": "prompt",
            "kind": "chat",
            "label": "Garden name",
            "initial": "Garden",
            "var": "answer",
            "then": [
              {
                "type": "message",
                "message": "&aSaved {{ input.value }}"
              }
            ]
          }
        ]
      }
    }
  ]
}''',
  ),
  (
    'menu',
    'prompt-sign',
    r'''
{
  "offset": [
    0,
    1.6,
    3
  ],
  "lockPosition": true,
  "components": [
    {
      "id": "action",
      "offset": [
        0,
        0.2,
        0
      ],
      "data": {
        "type": "button",
        "icon": {
          "type": "text",
          "text": "&6Name the garden",
          "style": {
            "scaleX": 0.8,
            "scaleY": 0.8,
            "scaleZ": 0.8
          }
        },
        "actions": [
          {
            "type": "prompt",
            "kind": "sign",
            "label": "Garden name",
            "initial": "Garden",
            "var": "answer",
            "then": [
              {
                "type": "message",
                "message": "&aSaved {{ input.value }}"
              }
            ]
          }
        ]
      }
    }
  ]
}''',
  ),
  (
    'menu',
    'sky-transition',
    r'''
{
  "offset": [
    0,
    1.6,
    3
  ],
  "lockPosition": true,
  "components": [
    {
      "id": "action",
      "offset": [
        0,
        0.2,
        0
      ],
      "data": {
        "type": "button",
        "icon": {
          "type": "text",
          "text": "&6Night sky",
          "style": {
            "scaleX": 0.8,
            "scaleY": 0.8,
            "scaleZ": 0.8
          }
        },
        "actions": [
          {
            "type": "sky",
            "purpose": "garden-demo",
            "time": "18000",
            "weather": "clear",
            "fadeTicks": 40
          }
        ]
      }
    }
  ]
}''',
  ),
  (
    'channel',
    'global',
    r'''
{
  "schemaVersion": 2,
  "revision": 1,
  "show": "true",
  "channel": {
    "name": "global",
    "aliases": [
      "g"
    ],
    "default": true,
    "scope": "global",
    "radius": 0,
    "permission": "",
    "priority": 0,
    "cooldownTicks": 0
  },
  "format": "<hover:show_text:'{{ card }}'>{{ sender.groupName != '' ? '&7[' + sender.groupName + ']' : '' }}</hover> &f{{ sender.name }}&8: &f{{ message }}",
  "card": [
    "&6{{ sender.name }}",
    "&7World &f{{ sender.worldName }}"
  ],
  "mentions": {
    "enabled": true,
    "pattern": "@{name}",
    "render": "<gold><bold>@{{ mention.name }}</bold></gold>",
    "messageFormat": "<yellow>{{ sender.name }}: {{ message }}</yellow>",
    "sound": "minecraft:block.note_block.bell",
    "permission": "gloss.chat.mention"
  },
  "items": {
    "enabled": true,
    "token": "[item]",
    "permission": "gloss.chat.item"
  },
  "links": {
    "enabled": true,
    "render": "&9&n{{ link.host }}"
  },
  "filters": [],
  "filtering": {
    "syntax": "re2"
  },
  "throttle": {
    "repeatWindowTicks": 100,
    "maxRepeats": 1,
    "minIntervalTicks": 10
  },
  "variants": []
}''',
  ),
  (
    'channel',
    'private',
    r'''
{
  "schemaVersion": 2,
  "revision": 1,
  "show": "true",
  "channel": {
    "name": "private",
    "aliases": [],
    "default": false,
    "scope": "direct",
    "radius": 0,
    "permission": "",
    "priority": 100,
    "cooldownTicks": 0
  },
  "format": "&7[&d{{ sender.name }} &7-> &d{{ recipient.name }}&7] &f{{ message }}",
  "card": [],
  "mentions": {
    "enabled": false
  },
  "items": {
    "enabled": true,
    "token": "[item]",
    "permission": "gloss.chat.item"
  },
  "links": {
    "enabled": true,
    "render": "&9&n{{ link.host }}"
  },
  "filters": [],
  "filtering": {
    "syntax": "re2"
  },
  "throttle": {
    "repeatWindowTicks": 0,
    "maxRepeats": 1,
    "minIntervalTicks": 0
  },
  "variants": []
}''',
  ),
  (
    'tablist',
    'tablist',
    r'''
{
  "schemaVersion": 3,
  "revision": 1,
  "show": true,
  "headerFooter": {
    "enabled": true,
    "show": true,
    "presentation": {
      "header": "&d&lGloss",
      "footer": "&7VolmitSoftware.com"
    },
    "variants": []
  },
  "listNames": {
    "enabled": true,
    "show": true,
    "presentation": {
      "format": "$player"
    },
    "variants": [
      {
        "id": "operator",
        "priority": 100,
        "when": "subject.op",
        "presentation": {
          "format": "&6$player"
        }
      }
    ]
  }
}''',
  ),
  (
    'realDrops',
    'default',
    r'''
{
  "show": true,
  "schemaVersion": 4,
  "revision": 1,
  "presentation": {
    "limits": {
      "updateIntervalTicks": 2,
      "settledPollIntervalTicks": 20,
      "maxVisualsPerStack": 3,
      "maxVisualsPerChunk": 128,
      "viewRange": 32.0,
      "spread": 0.18
    },
    "scale": {
      "defaultScale": 0.4,
      "flatItems": 0.65,
      "thinBlocks": 0.45
    },
    "motion": {
      "tumble": true,
      "speedMultiplier": 1.35,
      "degreesPerSecondX": 160.0,
      "degreesPerSecondY": 120.0,
      "degreesPerSecondZ": 100.0,
      "variance": 0.2,
      "changeOnBounce": true,
      "velocityInfluence": 0.35,
      "submergedSpinMultiplier": 0.35,
      "groundRollMultiplier": 1.0
    },
    "landing": {
      "mode": "NATURAL",
      "tiltDegrees": 10.0,
      "randomYaw": true,
      "transitionTicks": 4,
      "faceAttraction": 0.55,
      "movingFaceAttraction": 0.15,
      "alignmentDegrees": 0.5,
      "settleDelayTicks": 4
    },
    "labels": {
      "enabled": true,
      "yOffset": 0.55,
      "format": "&7{count}x {type}",
      "useItemDisplayNames": true,
      "names": {},
      "bundle": {
        "format": "&7Bundle &8(&7{total} items&8): &7{contents}",
        "entryLimit": 3,
        "vertical": true,
        "headerFormat": "&eBundle &8(&e{total} items&8)",
        "entryFormat": "&7- &f{count}x {type}",
        "moreFormat": "&8+{remaining} more"
      },
      "style": {
        "billboard": "center",
        "shadow": true,
        "seeThrough": true,
        "textAlignment": "center",
        "backgroundArgb": "#50000000",
        "textOpacity": 255,
        "lineWidth": 16384,
        "blockLight": null,
        "skyLight": null,
        "viewRange": 0.5,
        "shadowRadius": 0,
        "shadowStrength": 0,
        "cullingWidth": 0,
        "cullingHeight": 0,
        "glowColor": null,
        "scaleX": 0.85,
        "scaleY": 0.85,
        "scaleZ": 0.85
      },
      "box": {
        "enabled": false,
        "padding": 4,
        "borderWidth": 1,
        "backgroundArgb": "#B31B1B22",
        "borderArgb": "#FFAAAAAA"
      },
      "show": true,
      "preserveCustomNames": true
    },
    "filters": {
      "disabledWorlds": [],
      "materialBlacklist": [
        "BEDROCK",
        "BARRIER"
      ],
      "onlyPlayerDrops": false
    },
    "physics": {
      "enabled": false,
      "gravityMultiplier": 1.0,
      "bounce": 0.0,
      "waterBuoyancy": 0.0,
      "waterDrag": 0.0
    },
    "script": {
      "enabled": false,
      "vars": {},
      "offset": {
        "x": "0",
        "y": "0",
        "z": "0"
      },
      "rotation": {
        "x": "0",
        "y": "0",
        "z": "0"
      },
      "scale": {
        "x": "1",
        "y": "1",
        "z": "1"
      },
      "glow": "",
      "visible": "true"
    },
    "particleLayers": []
  },
  "variants": [],
  "audience": {
    "when": "true"
  }
}''',
  ),
  (
    'behavior',
    'welcome',
    r'''
{
  "schemaVersion": 2,
  "revision": 1,
  "enabled": true,
  "allowServerCommands": false,
  "state": {
    "welcomed": {
      "scope": "player",
      "type": "boolean",
      "default": false
    },
    "visits": {
      "scope": "player",
      "type": "number",
      "default": 0
    },
    "event": {
      "scope": "global",
      "type": "string",
      "default": "none"
    }
  },
  "on": [
    {
      "trigger": "join",
      "when": "!state.welcomed",
      "do": [
        {
          "type": "delay",
          "ticks": 40
        },
        {
          "type": "message",
          "message": "&6Welcome, &f{{ viewer.name }}&6."
        },
        {
          "type": "setState",
          "key": "welcomed",
          "value": "true"
        },
        {
          "type": "addState",
          "key": "visits",
          "value": "1"
        }
      ]
    },
    {
      "trigger": "interval",
      "everyTicks": 1200,
      "scope": "global",
      "do": [
        {
          "type": "broadcast",
          "message": "&7The event is &f{{ state.event }}&7."
        }
      ]
    }
  ]
}''',
  ),
  (
    'containerPreview',
    'chest',
    r'''
{
  "show": true,
  "match": {
    "blocks": [
      "CHEST",
      "TRAPPED_CHEST",
      "BARREL"
    ],
    "priority": 10,
    "vars": {
      "cols": 9,
      "maxRows": 6,
      "titleKey": "gloss.preview.theme.title.chest",
      "titleArg": "",
      "accent": "#F2A535"
    }
  },
  "variants": [
    {
      "blocks": [
        "TRAPPED_CHEST"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.trapped_chest",
        "accent": "#EC6464"
      }
    },
    {
      "blocks": [
        "BARREL"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.barrel",
        "accent": "#F2D451"
      }
    },
    {
      "blocks": [
        "*COPPER_CHEST"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.copper_chest",
        "accent": "#F2A535"
      }
    },
    {
      "blocks": [
        "WHITE_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "White",
        "accent": "#CBD0D9"
      }
    },
    {
      "blocks": [
        "ORANGE_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Orange",
        "accent": "#F2A535"
      }
    },
    {
      "blocks": [
        "MAGENTA_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Magenta",
        "accent": "#EC88EC"
      }
    },
    {
      "blocks": [
        "LIGHT_BLUE_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Light Blue",
        "accent": "#6FEAEA"
      }
    },
    {
      "blocks": [
        "YELLOW_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Yellow",
        "accent": "#F2D451"
      }
    },
    {
      "blocks": [
        "LIME_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Lime",
        "accent": "#6FE06F"
      }
    },
    {
      "blocks": [
        "PINK_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Pink",
        "accent": "#EC88EC"
      }
    },
    {
      "blocks": [
        "GRAY_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Gray",
        "accent": "#6E747E"
      }
    },
    {
      "blocks": [
        "LIGHT_GRAY_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Light Gray",
        "accent": "#A6ACB6"
      }
    },
    {
      "blocks": [
        "CYAN_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Cyan",
        "accent": "#3AC4C4"
      }
    },
    {
      "blocks": [
        "PURPLE_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Purple",
        "accent": "#B152DA"
      }
    },
    {
      "blocks": [
        "BLUE_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Blue",
        "accent": "#5E82FF"
      }
    },
    {
      "blocks": [
        "BROWN_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Brown",
        "accent": "#F2A535"
      }
    },
    {
      "blocks": [
        "GREEN_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Green",
        "accent": "#3FB84F"
      }
    },
    {
      "blocks": [
        "RED_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Red",
        "accent": "#EC6464"
      }
    },
    {
      "blocks": [
        "BLACK_SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Black",
        "accent": "#202028"
      }
    },
    {
      "blocks": [
        "SHULKER_BOX"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.shulker",
        "titleArg": "Purple",
        "accent": "#B152DA"
      }
    }
  ],
  "card": {
    "show": true,
    "title": "'&f&l' + (customName != '' ? customName : (plain(lang(vars.titleKey, vars.titleArg == '' ? blockTypeName : vars.titleArg)) != '' ? plain(lang(vars.titleKey, vars.titleArg == '' ? blockTypeName : vars.titleArg)) : blockTypeName))",
    "accent": "vars.accent"
  },
  "elements": [
    {
      "type": "slot",
      "show": true,
      "repeat": {
        "count": "min(vars.cols * clamp(ceil(inventory.size / vars.cols), 1, vars.maxRows), inventory.size)",
        "var": "i"
      },
      "x": "round((mod(i, vars.cols) - (vars.cols - 1) / 2) * 20)",
      "y": "round(((clamp(ceil(inventory.size / vars.cols), 1, vars.maxRows) - 1) / 2 - floor(i / vars.cols)) * 20)",
      "size": 18,
      "index": "i"
    }
  ],
  "scale": 0.65,
  "viewDistance": 10
}''',
  ),
  (
    'containerPreview',
    'furnace',
    r'''
{
  "show": true,
  "match": {
    "blocks": [
      "FURNACE",
      "BLAST_FURNACE",
      "SMOKER"
    ],
    "priority": 10,
    "vars": {
      "style": "furnace",
      "segments": 8,
      "wellColor": "#FF15151B",
      "fill": "#FFF2A535",
      "pulseBright": "#FFFFD978",
      "pulseDim": "#FF8A5E1E",
      "chase": "#FF9A5E22",
      "idle": "#FF2A2A33",
      "flame0": "#FFE2641E",
      "flame1": "#FFF2A535",
      "flame2": "#FFF7D14C",
      "smoke0": "#FF5E5E66",
      "smoke1": "#FF8A8A92",
      "smoke2": "#FFB8B8C0",
      "activeItemKey": "gloss.preview.state.smelting_item",
      "activeKey": "gloss.preview.state.smelting",
      "stateColor": "<#F2A535>",
      "surgeColor": "<#FFD978>",
      "titleKey": "gloss.preview.theme.title.furnace",
      "accent": "#F2A535"
    }
  },
  "variants": [
    {
      "blocks": [
        "BLAST_FURNACE"
      ],
      "vars": {
        "style": "blast",
        "fill": "#FF6FB8E8",
        "pulseBright": "#FFE8F7FF",
        "pulseDim": "#FF2E5E80",
        "chase": "#FF4FA8D8",
        "idle": "#FF23262E",
        "flame0": "#FF4FA8E8",
        "flame1": "#FF8ED4FF",
        "flame2": "#FFE8F7FF",
        "activeItemKey": "gloss.preview.state.blasting_item",
        "activeKey": "gloss.preview.state.blasting",
        "stateColor": "<#6FB8E8>",
        "surgeColor": "<#E8F7FF>",
        "titleKey": "gloss.preview.theme.title.blast_furnace",
        "accent": "#6FEAEA"
      }
    },
    {
      "blocks": [
        "SMOKER"
      ],
      "vars": {
        "style": "smoker",
        "fill": "#FFC8893A",
        "pulseBright": "#FFF2C878",
        "pulseDim": "#FF6E4A1E",
        "chase": "#FF8A6234",
        "idle": "#FF2A2A33",
        "flame0": "#FFE25822",
        "flame1": "#FFF2A535",
        "flame2": "#FFC23B22",
        "activeItemKey": "gloss.preview.state.smoking_item",
        "activeKey": "gloss.preview.state.smoking",
        "stateColor": "<#C8893A>",
        "surgeColor": "<#F2C878>",
        "titleKey": "gloss.preview.theme.title.smoker",
        "accent": "#F2D451"
      }
    }
  ],
  "card": {
    "show": true,
    "title": "'&f&l' + (customName != '' ? customName : plain(lang(vars.titleKey)))",
    "accent": "vars.accent"
  },
  "elements": [
    {
      "show": true,
      "type": "slot",
      "x": -40,
      "y": 10,
      "size": 18,
      "index": 0
    },
    {
      "show": true,
      "type": "slot",
      "x": -40,
      "y": -10,
      "size": 18,
      "index": 1
    },
    {
      "show": true,
      "type": "slot",
      "x": 40,
      "y": 10,
      "size": 18,
      "index": 2
    },
    {
      "type": "cell",
      "show": true,
      "repeat": {
        "count": "vars.segments",
        "var": "i"
      },
      "x": "-24 + i * 7",
      "y": 10,
      "size": 5,
      "color": "cookTime > 0 && cookTimeTotal > 0 ? (i < floor(cookTime / cookTimeTotal * vars.segments) ? (surge.active ? (mod(floor(cookTime / 2) + i, 2) == 0 ? vars.pulseBright : vars.fill) : vars.fill) : (i == floor(cookTime / cookTimeTotal * vars.segments) ? (mod(floor(cookTime / 4), 2) == 0 ? vars.pulseBright : vars.pulseDim) : vars.wellColor)) : (burnTime > 0 && i == mod(floor(burnTime / 4), vars.segments) ? vars.chase : vars.wellColor)"
    },
    {
      "type": "cell",
      "show": "vars.style != 'blast'",
      "x": -20,
      "y": -10,
      "size": 12,
      "color": "burnTime > 0 ? palette([vars.flame0, vars.flame1, vars.flame2], floor(burnTime / (surge.active ? 2 : 4))) : vars.idle"
    },
    {
      "type": "cell",
      "show": "vars.style == 'blast'",
      "repeat": {
        "count": 3,
        "var": "vent"
      },
      "x": "-20 + vent * 8",
      "y": -10,
      "size": 6,
      "color": "burnTime > 0 ? palette([vars.flame0, vars.flame1, vars.flame2], floor(burnTime / (surge.active ? 2 : 4)) + vent) : vars.idle"
    },
    {
      "type": "cell",
      "show": "vars.style == 'smoker'",
      "repeat": {
        "count": 2,
        "var": "wisp"
      },
      "x": "wisp == 0 ? -8 : 2",
      "y": -10,
      "size": "wisp == 0 ? 8 : 6",
      "color": "burnTime > 0 ? palette([vars.smoke0, vars.smoke1, vars.smoke2], floor(burnTime / (surge.active ? 2 : 4)) + wisp + 1) : vars.idle"
    },
    {
      "type": "label",
      "show": true,
      "x": 0,
      "y": -32,
      "text": "(cookTime > 0 && cookTimeTotal > 0 ? vars.stateColor + lang(occupied(0) ? vars.activeItemKey : vars.activeKey, occupied(0) ? itemName(0) : round(cookTime * 100 / cookTimeTotal), round(cookTime * 100 / cookTimeTotal)) : (burnTime > 0 && occupied(0) ? '&e' + lang('gloss.preview.state.heating') : (occupied(0) && !occupied(1) ? '&c' + lang('gloss.preview.state.needs_fuel') : (!occupied(0) ? '&7' + lang('gloss.preview.state.no_input') : '&7' + lang('gloss.preview.state.waiting'))))) + (surge.active ? vars.surgeColor + lang('gloss.preview.state.surge_suffix', surge.gain == floor(surge.gain) ? str(surge.gain) : fixed(surge.gain, 1)) : '')"
    },
    {
      "type": "label",
      "show": true,
      "x": 0,
      "y": -46,
      "text": "(burnTime > 0 ? '&e' + lang('gloss.preview.stat.fuel_seconds', fuelSeconds) : (occupied(1) ? '&7' + lang('gloss.preview.stat.fuel_ready') : '&8' + lang('gloss.preview.stat.no_fuel'))) + (bankedXp >= 0 ? '<dark_gray>  •  </dark_gray>' + (bankedXp > 0 ? '<green>' + lang('gloss.preview.stat.xp_gain', bankedXp == floor(bankedXp) ? str(bankedXp) : fixed(bankedXp, 1)) + '</green>' : '<dark_gray>' + lang('gloss.preview.stat.xp_zero') + '</dark_gray>') : '')"
    }
  ],
  "scale": 0.65,
  "viewDistance": 10
}''',
  ),
  (
    'containerPreview',
    'brewing_stand',
    r'''
{
  "show": true,
  "match": {
    "blocks": [
      "BREWING_STAND"
    ],
    "priority": 10,
    "vars": {
      "segments": 6,
      "fuelCells": 3,
      "bottleSlots": 3,
      "wellColor": "#FF15151B",
      "fill": "#FFB152DA",
      "pulseBright": "#FFE8A6F2",
      "pulseDim": "#FF5E2E78",
      "bubble": "#FFD98AE8",
      "fuelColor": "#FFF2A535",
      "stateColor": "<#B152DA>",
      "surgeColor": "<#E8A6F2>",
      "titleKey": "gloss.preview.theme.title.brewing_stand",
      "accent": "#EC88EC"
    }
  },
  "card": {
    "show": true,
    "title": "'&f&l' + (customName != '' ? customName : plain(lang(vars.titleKey)))",
    "accent": "vars.accent"
  },
  "elements": [
    {
      "show": true,
      "type": "slot",
      "x": 0,
      "y": 16,
      "size": 18,
      "index": 3
    },
    {
      "show": true,
      "type": "slot",
      "x": -44,
      "y": 16,
      "size": 18,
      "index": 4
    },
    {
      "type": "slot",
      "show": true,
      "repeat": {
        "count": "vars.bottleSlots",
        "var": "bottle"
      },
      "x": "(bottle - 1) * 24",
      "y": -12,
      "size": 18,
      "index": "bottle"
    },
    {
      "type": "cell",
      "show": true,
      "repeat": {
        "count": "vars.segments",
        "var": "i"
      },
      "x": 44,
      "y": "18 - i * 7",
      "size": 5,
      "color": "brewTime > 0 ? (i < floor(clamp(1 - brewTime / brewTotal, 0, 1) * vars.segments) ? (surge.active ? (mod(floor(brewTime / 2) + i, 2) == 0 ? vars.pulseBright : vars.fill) : vars.fill) : (i == floor(clamp(1 - brewTime / brewTotal, 0, 1) * vars.segments) ? (mod(floor(brewTime / 4), 2) == 0 ? vars.pulseBright : vars.pulseDim) : (mod(floor(brewTime / 4) + i * 2, 7) == 0 ? vars.bubble : vars.wellColor))) : vars.wellColor"
    },
    {
      "type": "cell",
      "show": true,
      "repeat": {
        "count": "vars.fuelCells",
        "var": "i"
      },
      "x": -44,
      "y": "-12 + i * 7",
      "size": 5,
      "color": "i < ceil(clamp(fuelLevel, 0, maxFuel) / maxFuel * vars.fuelCells) ? vars.fuelColor : vars.wellColor"
    },
    {
      "type": "label",
      "show": true,
      "x": 0,
      "y": -32,
      "text": "(brewTime > 0 ? vars.stateColor + lang('gloss.preview.state.brewing', round(clamp(1 - brewTime / brewTotal, 0, 1) * 100)) : (occupied(3) && (occupied(0) || occupied(1) || occupied(2)) && fuelLevel <= 0 ? '&c' + lang('gloss.preview.state.needs_blaze_powder') : (occupied(3) && (occupied(0) || occupied(1) || occupied(2)) ? '&7' + lang('gloss.preview.state.waiting') : (occupied(0) || occupied(1) || occupied(2) ? '&7' + lang('gloss.preview.state.no_ingredient') : '&8' + lang('gloss.preview.state.empty'))))) + (surge.active ? vars.surgeColor + lang('gloss.preview.state.surge_suffix', surge.gain == floor(surge.gain) ? str(surge.gain) : fixed(surge.gain, 1)) : '')"
    },
    {
      "type": "label",
      "show": true,
      "x": 0,
      "y": -46,
      "text": "(fuelLevel > 0 ? '&e' + lang('gloss.preview.stat.fuel_level', fuelLevel, maxFuel) : '&8' + lang('gloss.preview.stat.no_fuel')) + '<dark_gray>  •  </dark_gray>' + ((occupied(0) ? 1 : 0) + (occupied(1) ? 1 : 0) + (occupied(2) ? 1 : 0) > 0 ? '<light_purple>' + lang('gloss.preview.stat.bottles', (occupied(0) ? 1 : 0) + (occupied(1) ? 1 : 0) + (occupied(2) ? 1 : 0), vars.bottleSlots) + '</light_purple>' : '<dark_gray>' + lang('gloss.preview.stat.bottles', (occupied(0) ? 1 : 0) + (occupied(1) ? 1 : 0) + (occupied(2) ? 1 : 0), vars.bottleSlots) + '</dark_gray>')"
    }
  ],
  "scale": 0.65,
  "viewDistance": 10
}''',
  ),
  (
    'containerPreview',
    'beehive',
    r'''
{
  "show": true,
  "match": {
    "blocks": [
      "BEEHIVE",
      "BEE_NEST"
    ],
    "priority": 10,
    "vars": {
      "cells": 3,
      "beeColor": "#FF8A6618",
      "wellColor": "#FF15151B",
      "titleKey": "gloss.preview.theme.title.beehive",
      "accent": "#F2D451"
    }
  },
  "variants": [
    {
      "blocks": [
        "BEE_NEST"
      ],
      "vars": {
        "titleKey": "gloss.preview.theme.title.bee_nest"
      }
    }
  ],
  "card": {
    "show": true,
    "title": "'&f&l' + plain(lang(vars.titleKey))",
    "accent": "vars.accent"
  },
  "elements": [
    {
      "type": "cell",
      "show": true,
      "repeat": {
        "count": "vars.cells",
        "var": "i"
      },
      "x": "round((i - (vars.cells - 1) / 2) * 20)",
      "y": 0,
      "size": 18,
      "color": "i < bees ? vars.beeColor : vars.wellColor"
    },
    {
      "type": "label",
      "show": true,
      "x": 0,
      "y": 21,
      "text": "'&6' + lang('gloss.preview.stat.bees_and_honey', bees, maxBees, honey, maxHoney)"
    }
  ],
  "scale": 0.65,
  "viewDistance": 10
}''',
  ),
  (
    'animation',
    'scanner',
    r'''
{
  "schemaVersion": 1,
  "revision": 1,
  "show": true,
  "mode": "ascend",
  "frameIntervalMs": 1000,
  "frames": [
    "{{ scanner('BOOSTED', '&7', '&a', floor(time.seconds * 4)) }}"
  ]
}''',
  ),
  (
    'panel',
    'garden-demo',
    r'''
{
  "schemaVersion": 2,
  "view": "canvas",
  "runtimeBoardId": "garden-demo",
  "runtimeBoard": {
    "schemaVersion": 3,
    "id": "garden-demo",
    "uuid": "6f6c1f0e-3f0a-4c55-9d6e-0f5a2f1c7b11",
    "revision": 1,
    "rootMenuId": "panel-showcase",
    "transform": {
      "worldKey": "minecraft:overworld",
      "worldUuid": "00000000-0000-0000-0000-000000000000",
      "x": -2.9,
      "y": 74.6,
      "z": 8.5,
      "yaw": 152,
      "pitch": 0,
      "roll": 0,
      "scale": 1
    },
    "follow": {
      "mode": "none",
      "targetPlayerUuid": null,
      "rotation": "fixed"
    },
    "visibility": {
      "mode": "public",
      "viewPermission": null,
      "interactPermission": null,
      "viewRange": 48,
      "interactionRange": 12
    },
    "show": true
  }
}''',
  ),
];
