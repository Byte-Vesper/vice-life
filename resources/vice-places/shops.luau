-- Approximate blocks. Never use these display positions as NPC ground.
-- See CREDITS.txt for the map data and license.
CityShops={
    {key="southside",name="Slinger · Southside",x=-1759,y=-2402},
    {key="tequesta",name="Slinger · Tequesta",x=-999,y=-972},
    {key="peacock",name="Nola · Peacock Bay",x=-1410,y=-1578},
    {key="downtown",name="Alpha Sports · Downtown",x=-767,y=-224},
    {key="ocean",name="Slinger · Ocean Beach",x=1567,y=1399},
    {key="decor",name="Nola · Decor District",x=-341,y=2237},
    {key="waning",name="Mid · Waning Sands",x=-264,y=4093},
    {key="capri",name="Nola · Capri",x=-6992,y=329},
}

-- Public map references only. Use the native chair when you reach a salon.
CityServices={
    {key="salon/f8a1b91c",name="Carolinestarling Barber",kind="salon",x=-2770,y=4338,z=0,radius=26},
    {key="salon/6c53764a",name="Pearlhousesalon",kind="salon",x=-6329,y=3282,z=0,radius=26},
    {key="salon/6a16b093",name="A Better You",kind="salon",x=-1239,y=2905,z=0,radius=26},
    {key="salon/5ab34098",name="Onyx Salon",kind="salon",x=-171,y=2186,z=0,radius=26},
    {key="salon/c46ad8b3",name="Clip & Fade",kind="salon",x=-290,y=1808,z=0,radius=26},
    {key="salon/169f8e23",name="Oomph!",kind="salon",x=1906,y=1618,z=0,radius=26},
    {key="salon/f1e2873a",name="Crosstown Cutz",kind="salon",x=-637,y=1194,z=0,radius=26},
    {key="salon/92b45d16",name="Fabiolas Salon",kind="salon",x=-1214,y=1126,z=0,radius=26},
    {key="salon/4920a7d0",name="Salon Belle",kind="salon",x=-1307,y=810,z=0,radius=26},
    {key="salon/8c56b0fc",name="Bellissima Hair Salon",kind="salon",x=-2810,y=754,z=0,radius=26},
    {key="salon/661b54a9",name="Gabriel Wexler",kind="salon",x=1828,y=602,z=0,radius=26},
    {key="salon/7308f14d",name="Hair By Clair",kind="salon",x=-6942,y=175,z=0,radius=26},
    {key="salon/6f1b893b",name="Salonparez",kind="salon",x=-1054,y=150,z=0,radius=26},
    {key="salon/a48b34da",name="Au Courant",kind="salon",x=-1200,y=-1748,z=0,radius=26},
    {key="salon/8429d4a0",name="L. S. Hair & Beauty",kind="salon",x=-4949,y=-3353,z=0,radius=26},
    {key="salon/e790967c",name="Sara's Unisex Salon",kind="salon",x=-2562,y=-3403,z=0,radius=26},
    {key="salon/8944c3b8",name="Kurts Barber",kind="salon",x=-2572,y=-3550,z=0,radius=26},
    {key="salon/13cea87f",name="Barnacle Beauties",kind="salon",x=-3203,y=-6686,z=0,radius=26},
}

-- The menus are Vice Life services. Store names and blocks are map references.
for _,s in {
    {key="food/a17cc37a",name="Milk King - Ocean Beach",kind="cafe",x=1632,y=309,z=0,radius=30},
    {key="food/28cdebbb",name="Torreri Bread - Downtown",kind="cafe",x=-334,y=231,z=0,radius=30},
    {key="food/1bf5cfae",name="Mamma Cita's Cafe - Tequesta",kind="cafe",x=-937,y=-992,z=0,radius=30},
    {key="food/d77292a1",name="Blend Coffee House",kind="cafe",x=-1249,y=-1614,z=0,radius=30},
    {key="food/17e9bb6a",name="Reggie's Family Soul Food",kind="cafe",x=-1977,y=-1998,z=0,radius=30},
    {key="food/c41edc27",name="247 - Ocean Beach",kind="market",x=1801,y=311,z=0,radius=30},
    {key="food/9a2760ad",name="247 - Downtown",kind="market",x=-897,y=106,z=0,radius=30},
    {key="food/123658c6",name="Xero Food Mart - Tequesta",kind="market",x=-1108,y=-884,z=0,radius=30},
    {key="food/40826b4d",name="Wells Rosa",kind="market",x=-1266,y=-1772,z=0,radius=30},
    {key="food/1512ca48",name="RON Stop'N'Snack - Southside",kind="market",x=-1713,y=-1773,z=0,radius=30},
} do table.insert(CityServices,s) end