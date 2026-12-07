/*
	Power meter enclosure
	copyright 2026 by steve walker
	released under the GNU GPL v3

	Hinged, magnet-closing project box for the Wi-Fi power meter, built
	with the HD Project Box Builder (https://github.com/swalker2600/HDHingeBox).

	This configuration has:
	  - a 1.3" 128x64 OLED window in the lid
	  - an XT60 male port on each end of the base (power in / power out)
	  - a USB slot in the right side of the lid for the microcontroller

	See the HDHingeBox README for the full list of options, cutouts and
	addons.
*/

include <lib/hdbox-utils.scad>

$fa = 1;
$fs = ($preview) ? 1 : 0.1;
$fn = 30;

// ===============================================================
// display / build options
// ===============================================================

inplace       = false;  // true = show assembled, false = laid out for printing
showtop       = true;
showBase      = true;
showBasePlate = false;
showButtons   = true;   // include the print-in-place button caps

// ===============================================================
// major options
// ===============================================================

hinges          = true;
magHoles        = true;   // magnet closers (false = screw-down lid)
screwHoles      = false;
supports        = false;  // full height corner supports
taperedSupports = true;   // tapered corner supports (less material)
lipHeight       = 0;      // rain tight lip/seal around top edges
rims            = true;   // stiffening rim around the open end of each half
basePlate       = false;  // put all base/bottom addons onto a 1mm drop-in plate

/* example: hinged box with angled top
	magHoles = true;
	hinges   = true;
	angle    = 10;
*/

/* example: flat box with screw-down top
	magHoles   = false;
	screwHoles = true;
	hinges     = false;
	angle      = 0;
*/

// ===============================================================
// box dimensions (inside, mm)
// ===============================================================

angle      = 0;    // lid slope in degrees
width      = 90;
depth      = 45;
topHeight  = 15;
baseHeight = 27;
height     = topHeight + baseHeight;

iradius  = 4.2;    // inside corner radius (>= supportRadius, 4.2 for 6mm magnets)
chamfer  = 0.5;    // outside edge chamfer
ichamfer = 0.5;    // inside edge chamfer

ws              = 1.2;  // wall size
topThickness    = 2;
bottomThickness = 1.2;

// hinges
numHinges  = 2;
hingeBore  = 3;
hingeDia   = hingeBore*2.5;
hingeWidth = 25/3;   // screw length / 3  (M3x25 screw)

// magnets / corner supports
magDia        = 6;   // set to the magnets you plan on using
supportBore   = (magHoles) ? magDia : 2.8;
supportWS     = 1.2;
supportDia    = supportBore + supportWS*2;
supportRadius = supportDia/2;
supportShift  = 0;
supportCollar = 8;   // how far the tapered support collar comes down

// derived values - don't edit
radius     = iradius + ichamfer + ws;
ir         = radius - ws - ichamfer;
or         = ir + ws;
totalDepth = depth + (radius-iradius)*2 + hingeDia/2;
slope      = tan(angle/2) * totalDepth;

/*
	Test part: intersect the box with a width x depth x height block
	around the center so you can print a small test piece.
*/
testPart   = false;
testWidth  = (testPart) ? 80  : width*2;
testDepth  = (testPart) ? 60  : depth*2;
testHeight = (testPart) ? 999 : (topHeight+baseHeight)*2;

// button defaults
buttonAngle       = 25;   // smaller angle = less gap, harder to print in place
buttonSize        = 15;   // diameter at the large end
buttonSides       = 4;    // 4 = square, 30 = roundish
buttonSwitchWidth = 7;    // 6x6 micro switches + wiggle room
buttonSwitchHeight= 7;    // fits 6x6x5 micro switches
buttonOffset      = 3.0;  // how far the button sticks up
buttonEFoot       = 0.2;  // enlarge frame hole for elephant foot

// ===============================================================
// sanity checks
// ===============================================================

assert(!hinges || lipHeight == 0, "hinges and lips are not compatible");
assert(baseHeight-slope > bottomThickness, "angle too sharp for baseHeight");
assert(topHeight >= topThickness, "topHeight must be >= topThickness");
assert(topHeight-slope > topThickness, "angle too sharp for topHeight");
assert(!showBasePlate || basePlate, "can not show basePlate if basePlate is false");

if(supportRadius > ir)
	echo("WARNING: supportRadius is larger than the inside corner radius");

// ===============================================================
// constants
// ===============================================================

// enable flags for cutout/addon entries
disable = 0;
enable  = 1;
debug   = 2;   // show with % (preview only, not rendered)

/*
	Side flags

	The box is two 5 sided boxes ("top" and "base") joined by a hinge.
	Parts are strings ("top"/"base"), sides are these numbers.  The open
	end of each half has no side, so sTop is an alias for sBottom: the
	"bottom" of the top half is the top of the finished box.

	These index the pos/rot arrays in locate(), so don't renumber them.
*/
sBottom = 0;
sTop    = sBottom;
sFront  = 1;
sBack   = 2;
sLeft   = 3;
sRight  = 4;

// part ids passed to process()
pBase  = 0;
pTop   = 1;
pPlate = 2;

// cutout/addon entry layout:
// [enable, part, side, x, y, rotate, "module", [args]]
indexEnable = 0;
indexPart   = 1;
indexSide   = 2;
indexWidth  = 3;
indexDepth  = 4;
indexRotate = 5;
indexModule = 6;
indexArgs   = 7;

// ===============================================================
// cutouts
// ===============================================================
/*
	Each entry: [enable, part, side, x, y, rotate, "module", [args]]

	enable - enable / disable / debug
	part   - "top" or "base"
	side   - sTop, sBottom, sFront, sBack, sLeft, sRight
	x, y   - position on that side (from its center)
	rotate - rotation about the wall normal
	module - one of the names handled in customCutouts()
	args   - module specific arguments

	There is no z: every module is centered on the wall.

	To develop a new module set testAllSides = enable and call your
	module from coTestModule() - it will be placed on every side.
*/

testAllSides = disable;

span = 70;   // layout helper used to keep entries in sync

cutouts = [
	[testAllSides,"top", sTop,  0,  0,0,"testModule"],
	[testAllSides,"top", sFront,0,-10,0,"testModule"],
	[testAllSides,"top", sBack, 0,-10,0,"testModule"],
	[testAllSides,"top", sLeft, 0, -5,0,"testModule"],
	[testAllSides,"top", sRight,0, -5,0,"testModule"],
	[testAllSides,"base",sTop,  0,-10,0,"testModule"],
	[testAllSides,"base",sFront,0,-10,0,"testModule"],
	[testAllSides,"base",sBack, 0, -5,0,"testModule"],
	[testAllSides,"base",sLeft, 0, -5,0,"testModule"],
	[testAllSides,"base",sRight,0, -5,0,"testModule"],

	/* more examples:
	[enable,"top", sTop, -width/2+20,0,0,"display-encoder"],
	[enable,"base",sBack,0,-baseHeight/2+bottomThickness+2+5.3,0,"usbc",[true]],
	[enable,"base",sBack,0,2,90,"powerbutton"],
	[enable,"base",sFront,10,-5,0,"usbc"],
	[enable,"top", sTop,0,-20,0,"cylinder",[40,4]],
	[enable,"top", sTop,0,30,0,"display242"],
	[enable,"top", sTop,span/2,-15,0,"button",[2,2,1,1,6]],
	[enable,"top", sTop,span/2-24,-8,0,"write",["3.3V",5,true]],
	*/

	// 1.3" oled
	[enable, "top",sTop,-width/2+26,0,0,"display13"],

	// 128x32 display
	[disable,"top",sTop,-20,9,0,"cube",[32,12,99]],

	// buttons / encoder
	[disable,"top",sTop,-20,-depth/2+12,0,"holes",[12,18]],
	[disable,"top",sTop,0,0,0,"display-encoder"],
	[disable,"top",sTop,0,-10,0,"cylinder",[7,99]],
	[disable,"top",sTop,0,-10,0,"holes",[7,45]],

	// power
	[disable,"base",sBack, -30,0,0,"xt60-female"],
	[enable, "base",sLeft,   0,0,0,"xt60-male"],
	[enable, "base",sRight,  0,0,0,"xt60-male"],
	[disable,"base",sLeft,  0,ws,0,"cube",[2,baseHeight,10]],

	// usb to mcu
	[enable,"top",sRight,0,-1,0,"cube",[12,7,21]],

	// 80mm fan hole + mounts
	[disable,"top",sTop,0,0,0,"holes",[4.5,fanHoleSpacing(80),fanHoleSpacing(80)]],
	[disable,"top",sTop,0,0,0,"cylinder",[75,4]],

	// row of xt60 ports on the back
	for(x=[0])
		[disable,"base",sBack,x,0,0,"xt60-male"],

	// labels for xt60 ports
	for(x=[-2:2])
		[disable,"base",sBack,width/5*x,-11,0,"write",[
			(x == 0) ? "PWR" : (x < 0) ? str(x+3) : str(x+2), 5, true]],

	// back wire slots
	for(x=[1,2])
		[disable,"base",sBack,width/6*x,-4,90,"usbc"],

	// front vents
	for(x=[-width/2+10:10:width/2-10])
		[disable,"base",sFront,x,-8,90,"usbc"],

	// side vents
	for(x=[-depth/2+10:10:depth/2-10])
		[disable,"base",sLeft,-x,-8,90,"usbc"],
	for(x=[-depth/2+10:10:depth/2-10])
		[disable,"base",sRight,-x,-8,90,"usbc"],
];

// ===============================================================
// addons
// ===============================================================

testAllSidesAO = disable;

addons = [
	[testAllSidesAO,"top", sTop,  0,0,0,"testModule"],
	[testAllSidesAO,"top", sFront,0,0,0,"testModule"],
	[testAllSidesAO,"top", sBack, 0,0,0,"testModule"],
	[testAllSidesAO,"top", sLeft, 0,0,0,"testModule"],
	[testAllSidesAO,"top", sRight,0,0,0,"testModule"],
	[testAllSidesAO,"base",sTop,  0,0,0,"testModule"],
	[testAllSidesAO,"base",sFront,0,0,0,"testModule"],
	[testAllSidesAO,"base",sBack, 0,0,0,"testModule"],
	[testAllSidesAO,"base",sLeft, 0,0,0,"testModule"],
	[testAllSidesAO,"base",sRight,0,0,0,"testModule"],

	[disable,"base",sBottom,0,depth/2-1,0,"standoffs",[4,2.8,15.8]],   // usb-c female red board
	[disable,"base",sBottom,-width/2+32,-depth/2+20,0,"pushcage",["relay-h/low"]],
	[disable,"base",sBottom, width/2-32,-depth/2+20,0,"pushcage",["relay-h/low"]],

	// extra stiffening rims can go anywhere
	[disable,"base",sBottom,0,0,0,"rim",[2,baseHeight]],
	[disable,"top", sBottom,0,0,0,"rim",[2,topHeight]],

	// button pref-board standoffs
	[disable,"top",sTop,-span/2,-15,0,"standoffs",[2,2.8,44.5,32]],
	[disable,"top",sTop, span/2,-15,0,"standoffs",[2,2.8,44.5,32]],

	[disable,"base",sBottom,0,-20,90,"pushcage",["esp32-s3"]],
	[disable,"base",sBottom,0,depth/2-30,0,"pushcage",["mini560-3.3"]],

	// cages for switch modules
	for(x=[-1.5:1.5])
		[disable,"base",sBottom,x*35,-20,90,"pushcage",["greenswitch"]],
];

// ===============================================================
// board presets for the pushcage / twistcage addons
// ===============================================================
/*
	["name", board width, board depth, board thickness]

	Use them by name or index, e.g.
	[enable,"base",sBottom,0,depth/2-40,0,"pushcage",["esp32-s3"]],
*/

parts = [
	["cccv-5a",             51.23, 26.21, 1.54],
	["mini560-3.3",         30.02, 18.48, 1.65],
	["relay-h/low",         50.25, 26.0,  1.1 ],
	["ac-transformer-lm358",51.78, 21.77, 1.56],
	["esp32-s3",            57.10, 28.06, 1.60],  // pushcage only
	["esp32-c3",            50.95, 20.98, 1.07],
	["promicro-usbc",       37,    18.21, 1.12],
	["h-bridge-dual",       21.04, 18.2,  1.54],
	["ina226",              21.2,  21.2,  1.61],
	["ina228",              25.3,  21.66, 1.66],
	["ads1256",             60.09, 35.00, 1.6 ],
	["mswitch",             34.10, 17.1,  1.2 ],
	["greenswitch",         46.5,  26,    1.2 ],
];

// ===============================================================
// build
// ===============================================================

rottopInplace = [-angle,180,0];
rottopPrint   = [0,0,0];
trtopInplace  = [0,-depth/2-ws-hingeDia/2,-topHeight];
trtopPrint    = [
	(width > depth) ? 0 : width+ws*2+5,
	(width > depth) ? depth/2+hingeDia/2+ws : -depth/2-ws-hingeDia/2,
	0
];

if(showtop)
	rotate((inplace) ? rottopInplace : rottopPrint)
		translate((inplace) ? trtopInplace : trtopPrint)
			process(top=pTop);

if(showBase)
	translate([0,-depth/2-ws-hingeDia/2,(inplace) ? -baseHeight : 0])
		process(top=pBase);

if(showBasePlate)
	translate([0,-depth/2-ws-hingeDia/2,(inplace) ? -baseHeight+0.001 : bottomThickness+1])
		process(top=pPlate);

module process(top) {
	height = (top) ? topHeight : baseHeight;

	intersection() {
		roundedCube([testWidth,testDepth,testHeight],center=true);

		difference() {
			union() {
				if(top == pPlate) {
					roundedCube([width-ichamfer-1,depth-ichamfer-1,1],radius=iradius,center=true);

					translate([0,0,-bottomThickness/2-1/2])
						customAddons(top=pBase,bottomOnly=true);
				} else {
					boxHalf(top=top);
					boxHinges(top=top);

					if(!basePlate || top == pTop)
						customAddons(top=top);

					if(taperedSupports)
						taperedSupports(top=top);

					if(supports)
						supports(top=top);

					if(rims)
						aoRim(thickness=ws,top=top,height=height-((top) ? 0 : lipHeight));
				}
			}

			if(top != pPlate) {
				if(magHoles)
					magHoles(top=top);

				if(screwHoles)
					screwHoles(top=top);

				customCutouts(top=top);

				if(lipHeight)
					coLidLip(ws=ws,top=top);
			}
		}
	}
}

// ===============================================================
// cutout / addon dispatch
// ===============================================================
/*
	Adding a new module:
	1. set testAllSides (or testAllSidesAO) = enable
	2. write the module from a top down, centered perspective
	3. call it from coTestModule() / aoTestModule()
	4. once it works on every side of both halves, add a name for it
	   in customCutouts() or customAddons()
*/

// does a cutout/addon entry belong to the half we're building?
function forPart(entry,top) =
	(entry[indexPart] == "top"  && top == pTop) ||
	(entry[indexPart] == "base" && top == pBase);

// show children normally, or as a % ghost when the entry is in debug mode
module showAs(mode) {
	if(mode == debug)
		%children();
	else
		children();
}

// rotate & translate children onto the side given by entry
module locate(entry,top=0) {
	height = (top) ? topHeight : baseHeight;
	s = entry[indexSide];

	pos = [ [0,0,0],
	        [0,-depth/2-ws,height/2],
	        [0, depth/2+ws,height/2],
	        [-width/2-ws,0,height/2],
	        [ width/2+ws,0,height/2] ];

	rot  = [ [0,0,0], [90,0,180], [90,0,0], [0,90,0], [0,-90,0] ];
	rot2 = [ [0,0,0], [0,0,0],    [0,0,0],  [90,0,0], [90,0,0]  ];

	translate(pos[s])
		translate([
			(s == sLeft || s == sRight) ? 0 : entry[indexWidth],
			(s == sBottom) ? entry[indexDepth] :
				(s == sLeft || s == sRight) ? entry[indexWidth] : 0,
			(s == sBottom) ? 0 : entry[indexDepth]
		])
			rotate(rot2[s])
				rotate(rot[s])
					rotate([0,0,entry[indexRotate]])
						children();
}

module customCutouts(top=0) {
	// wall thickness for each side
	thickness = [ (top) ? topThickness : bottomThickness, ws,ws,ws,ws ];

	for(entry = cutouts)
		if(entry[indexEnable] && forPart(entry,top)) {
			t    = thickness[entry[indexSide]];
			name = entry[indexModule];
			a    = entry[indexArgs];

			locate(entry,top)
				showAs(entry[indexEnable]) {
					if(name == "testModule")       coTestModule(ws=t);
					else if(name == "display-encoder") coDisplayEncoder(ws=t);
					else if(name == "display13")   coDisplay_128x64(ws=t);
					else if(name == "display242")  coDisplay_242(ws=t);
					else if(name == "display240")  coDisplay_240x240(ws=t);
					else if(name == "display1602") coDisplay_1602(ws=t);
					else if(name == "halo")        halo(ws=t,w=a[0],d=a[1]);
					else if(name == "knockout")    knockout(ws=t,rect=[a[0],a[1]],halo=a[2],spin=a[3],holes=a[4],hsize=a[5]);
					else if(name == "slots")       coSlots(ws=t,dia=a[0],length=a[1],count=a[2],vertical=a[3]);
					else if(name == "xt60-male")   coXt60Male(ws=t);
					else if(name == "xt60-female") coXt60Female(ws=t);
					else if(name == "usbc")        coUsbC(ws=t,halo=a[0]);
					else if(name == "zipcord")     coZipcord(ws=t);
					else if(name == "powerbutton") coPowerButton(ws=t);
					else if(name == "pot")         coPot(ws=t);
					else if(name == "iec")         coIec(ws=t);
					else if(name == "cylinder")    coCylinder(ws=t,d=a[0],halo=a[1]);
					else if(name == "cube")        coCube(ws=t,w=a[0],d=a[1],h=a[2],halo=a[3]);
					else if(name == "window")      coWindow(ws=t,w=a[0],d=a[1],radius=a[2]);
					else if(name == "button")      coButtons(ws=t,rows=a[0],cols=a[1],bSpan=a[2],bScale=a[3],bSides=a[4]);
					else if(name == "holes")       coHoles(ws=t,size=a[0],width=a[1],depth=a[2],shift=a[3]);
					else if(name == "write")       coWrite(ws=t,t=a[0],size=a[1],flip=a[2]);
					else echo(str("WARNING: unknown cutout module \"",name,"\""));
				}
		}
}

module customAddons(top=0,bottomOnly=false) {
	thickness = [ (top == pTop) ? topThickness : bottomThickness, ws,ws,ws,ws ];

	for(entry = addons)
		if(entry[indexEnable] && forPart(entry,top)
		   && (!bottomOnly || entry[indexSide] == sBottom)) {
			t    = thickness[entry[indexSide]];
			name = entry[indexModule];
			a    = entry[indexArgs];

			locate(entry,top)
				showAs(entry[indexEnable]) {
					if(name == "testModule")      aoTestModule(ws=t);
					else if(name == "standoffs")  aoStandoffs(ws=t,height=a[0],holeSize=a[1],width=a[2],depth=a[3]);
					else if(name == "estandoffs") aoEStandoffs(ws=t,height=a[0],holeSize=a[1],width=a[2],depth=a[3]);
					else if(name == "twistcage")  aoTwistCage(ws=t,s=a[0]);
					else if(name == "pushcage")   aoPushCage(ws=t,s=a[0]);
					else if(name == "cube")       aoCube(ws=t,w=a[0],d=a[1],h=a[2]);
					else if(name == "rim")        aoRim(thickness=t,top=top,size=a[0],height=a[1]);
					else echo(str("WARNING: unknown addon module \"",name,"\""));
				}
		}
}

/*
	All cutout (co) and addon (ao) modules take ws (wall size) with no
	default so it can't be forgotten.  customCutouts/customAddons pass
	the correct thickness for the side being used.
*/

module coTestModule(ws) {
	coIec(ws=ws);
}

module aoTestModule(ws) {
	aoStandoffs(ws,width=30,depth=10,height=10,holeSize=2.8);
}

// ===============================================================
// addon modules
// ===============================================================

/*
	Board cages

	pushCage  - push the board straight in; handles irregular boards
	            (e.g. esp32-s3 with dual usb and overhanging antenna).
	            Use on the top/bottom only.
	twistCage - twist the board in to lock it; regular rectangular
	            boards only, but can be printed on side walls.
*/

function partIndex(s) =
	is_string(s) ? search([s],parts)[0] : s;

module aoTwistCage(ws,s) {
	i = partIndex(s);
	assert(is_num(i) && i >= 0 && i < len(parts),str("unknown part: ",s));

	twistCage(ws=ws,width=parts[i][1],depth=parts[i][2],boardThickness=parts[i][3]);

	translate([0,0,ws])
		%text(parts[i][0],size=3,halign="center",valign="center");
}

module aoPushCage(ws,s) {
	i = partIndex(s);
	assert(is_num(i) && i >= 0 && i < len(parts),str("unknown part: ",s));

	pushCage(ws=ws,width=parts[i][1],depth=parts[i][2],boardThickness=parts[i][3]);

	translate([0,0,ws])
		%text(parts[i][0],size=3,halign="center",valign="center");
}

module pushCage(ws,width,depth,boardThickness) {
	clearance = 2;   // room under the board for through hole pins
	w = width;
	d = depth;
	h = 6;
	angle = 60;
	stepHeight = boardThickness/4;
	slop = 0.5;

	difference() {
		translate([0,0,ws])
			taperedCube([w+tan(angle)*h+1, d+tan(angle)*h+1, h],angle=angle,center=false);

		// teeth that grip the board as it's pushed in
		for(z=[0:stepHeight:h])
			translate([0,0,ws+z+stepHeight/2+clearance+0.1])
				taperedCube([w, d-0.5+z*1.75/h, stepHeight],center=true,flip=true,sides=[0,1],angle=angle);

		// cut out depth-wise
		translate([0,0,ws+h/2])
			taperedCube([w-4.8, d*2.5, h+0.1],flip=true,angle=angle);

		// cut out width-wise
		translate([0,0,ws+h/2])
			taperedCube([w*2.5, d-5, h+0.1],flip=true,angle=angle);

		// slot the board snaps into
		translate([0,0,ws+clearance+boardThickness/2])
			cube([w+slop, d+slop, boardThickness+0.2],center=true);
	}
}

module taperedCube(dims,angle=30,flip=false,sides=[1,1],center=true) {
	w = dims[0];
	d = dims[1];
	h = dims[2];
	inset = tan(angle) * h;

	translate([0,0,(center) ? 0 : h/2])
		rotate([0,(flip) ? 180 : 0,0])
			hull() {
				translate([0,0,h/2-0.001])
					cube([w-((sides[0]) ? inset : 0), d-((sides[1]) ? inset : 0), 0.01],center=true);
				translate([0,0,-h/2+0.001])
					cube([w,d,0.01],center=true);
			}
}

module twistCage(ws,width,depth,boardThickness) {
	clearance  = 3.8;   // room under the board for through hole pins
	bumpHeight = 0.8;   // size of the bumps that snap the board in
	h = 9;              // fixed - a lot of things change if this changes
	slop = 0.5;

	difference() {
		aoStandoffs(ws=ws,height=h,holeSize=2,width=width+slop,depth=depth+slop,bore=false);

		for(a=[0:1:15])
			translate([0,0,ws+boardThickness/2+clearance])
				rotate([0,0,a])
					cube([width+slop, depth+slop, boardThickness+bumpHeight+0.4],center=true);
	}

	// TODO: snap bumps.  The original called grid() without cols/rows so
	// they never rendered.  To try them, add 4 spheres (r=bumpHeight) at
	// [±(width+slop-6)/2, ±(depth+slop)/2+bumpHeight, ws+clearance-bumpHeight/2]
}

/*
	standoffs - 2 or 4 tapered screw mounts (e.g. for a circuit board).
	Tapered so they don't snap off at layer lines and so they can be
	printed on side walls without supports.
*/
module aoStandoffs(ws,height,holeSize,width,depth,bore=true) {
	h  = (height)   ? height   : 5;
	hs = (holeSize) ? holeSize : 2.8;
	t  = tan(30) * (h+hs+2);

	translate([0,0,ws-0.001])
		difference() {
			holes(width=width,depth=depth,size=hs+2,taper=-t,height=h,center=false);

			if(bore)
				holes(width=width,depth=depth,size=hs,height=h+0.01,center=false);
		}
}

// external standoffs - only works on side walls
module aoEStandoffs(ws,width,depth,height,holeSize) {
	translate([0,0,ws+0.1])
		rotate([0,180,0])
			aoStandoffs(ws=ws,height=height,holeSize=holeSize,width=width,depth=depth);
}

module aoCube(ws,w,d,h) {
	translate([0,0,ws+h/2])
		cube([w,d,h],center=true);
}

// stiffening rim around the outside of a box half
module aoRim(thickness,top,size,height) {
	assert(angle == 0,"can not use rims with angled tops");

	s = (size) ? size : ws*3;
	h = (height) ? height : (top == pTop) ? topHeight : baseHeight;
	rangle = 60;
	adj = (s/2) * tan(90-rangle);

	translate([0,0,h-s/2])
		difference() {
			hull() {
				for(side=[-1,1])
					translate([0,0,(s/2-0.1)*side])
						roundedCube([width+ws*2, depth+ws*2, 0.2],radius=radius-ichamfer,center=true);

				roundedCube([width+ws*2+adj*2, depth+ws*2+adj*2, 0.2],radius=radius-ichamfer,center=true);
			}

			// a rim at the open end would block the hinges
			if(hinges && ((top == pTop  && h == topHeight) ||
			              (top == pBase && h == baseHeight)))
				translate([0,0,s/2])
					hingeReserve();

			cube([width,depth,s*3],center=true);
		}
}

module hingeReserve() {
	for(i=[-(numHinges-1)/2:(numHinges-1)/2])
		translate([width/numHinges*i, depth/2+ws+hingeDia/2, 0])
			rotate([0,90,0])
				cylinder(h=hingeWidth*3+1,d=hingeDia+1,center=true);
}

// ===============================================================
// buttons (print-in-place, for 6x6 micro switches)
// ===============================================================

function pointsToMM(x) = 2.54*x;

buttonPoints = round(buttonSize / pointsToMM(1));
buttonSpan   = pointsToMM(buttonPoints);   // closest spacing that still lines up on 0.1" perfboard

/*
	tapered button
	w      - width at the large end
	h      - height (wall size)
	angle  - taper of the sides
	sides  - $fn of the button
	inside - true = the button itself, false = the hole in the frame
*/
module tButton(w,h,angle,sides,inside=false) {
	os = (inside) ? buttonOffset : 0;
	buttonGap   = tan(buttonAngle) * os;
	buttonWidth = w - buttonGap;
	hh = buttonSwitchHeight - os;

	difference() {
		rotate([0,0,180/sides-90])
			// enlarge the bottom of the frame hole to allow for elephant foot
			cylinder(h=h,d2=buttonWidth,d1=buttonWidth-tan(angle)*h+((inside) ? 0 : 0.3),$fn=sides,center=true);

		if(os)
			translate([0,0,h/2-hh/2])
				cube([buttonSwitchWidth,buttonSwitchWidth,hh+0.001],center=true);
	}
}

module coButtons(ws,rows,cols,bSpan,bScale,bSides) {
	r     = (rows)   ? rows   : 1;
	c     = (cols)   ? cols   : 1;
	bs    = (bScale) ? bScale : 1;
	sides = (bSides) ? bSides : buttonSides;
	s     = buttonSpan;

	xmid = (c*s)/2 - s/2;
	ymid = (r*s)/2 - s/2;

	// don't allow buttons so small they fall through the frame
	bottom1   = buttonSize - tan(buttonAngle)*ws;
	buttonGap = tan(buttonAngle) * buttonOffset;
	top2      = buttonSize - buttonGap;
	assert(bottom1+0.80 < top2,"button too small for hole. Try increasing topThickness or adjusting buttonAngle/buttonOffset");

	for(x=[0:c-1], y=[0:r-1])
		translate([x*s-xmid, y*s-ymid, ws/2])
			difference() {
				scale([bs,1,1])
					tButton(w=buttonSize,h=ws+0.001,angle=buttonAngle,sides=sides);

				if(showButtons)
					scale([bs,1,1])
						tButton(w=buttonSize,h=ws+0.001,angle=buttonAngle,sides=sides,inside=true);
			}
}

// ===============================================================
// cutout modules
// ===============================================================

module coLidLip(ws,top) {
	height = (top) ? topHeight : baseHeight;
	r = ws + ichamfer + iradius;
	slop = 0.2;

	translate([0,0,height-lipHeight+0.001])
		if(top)
			hull()
				roundedBox([width+slop-ws, depth+slop-ws, lipHeight],center=false,radius=r,ws=ws,
				           outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
		else
			difference() {
				roundedBox([width+0.001, depth+0.001, lipHeight],center=false,radius=r,ws=ws,
				           outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
				roundedBox([width-ws, depth-ws, lipHeight],center=false,radius=r,ws=ws,
				           outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
			}
}

module coHoles(ws,width,depth,shift,size) {
	translate([0,0,ws/2+((shift) ? shift : 0)])
		holes(width=width, depth=depth, size=size, height=ws+0.1);
}

module coCylinder(ws,d,halo) {
	cylinder(h=ws*2.1,d=d,center=true);
	roundHalo(ws=ws,d=d+halo);
}

module coCube(ws,w,d,h,halo) {
	cube([w,d,h],center=true);

	if(halo)
		halo(ws=ws,w=w+halo,d=d+halo);
}

module coWindow(ws,w,d,radius) {
	r = (radius) ? radius : max(w,d)/10;

	translate([0,0,ws/2])
		roundedCube([w*0.95, d*0.95, ws+0.001],radius=r,center=true);

	translate([0,0,ws])
		cube([w,d,ws],center=true);
}

module coPowerButton(ws) {
	cylinder(h=ws*2.1,d=7,center=true);
	halo(ws=ws,w=9,d=15,radius=3);
}

module coWrite(ws,t="t me!",size=8,height=2,flip=true) {
	linear_extrude(height=height,center=true)
		rotate([0,(flip) ? 180 : 0])
			text(t,size=size,halign="center",valign="center",font="DejaVu Sans:style=Condensed Bold Oblique");
}

module coPot(ws,halo=15,spin=0,notches=1) {
	rotate([0,0,spin]) {
		cylinder(h=ws*2.1,d=7.4,center=true);

		if(halo)
			halo(ws=ws,w=7.4+halo,d=7+halo,radius=10);

		if(notches)
			for(a=[0:notches])
				rotate([0,0,360/notches*a])
					arch(a=20,r1=18/2,r2=18/2,h=ws*2.1,t=3,flip=0,center=true);
	}
}

module coXt60Male(ws,halo=5) {
	cube([16,9,ws*2.1],center=true);
	holes(width=20.5,size=2.8,height=ws*2.1);
	halo(ws=ws,w=24+halo,d=9+halo);
}

module coXt60Female(ws,halo=13) {
	cube([19,12,ws*2.1],center=true);
	holes(width=25,size=3,height=ws*2.1);
	halo(ws=ws,w=19+halo,d=12+halo);
}

module coZipcord(ws,halo=3) {
	hull()
		holes(depth=3,size=4,height=ws+0.1);

	if(halo)
		halo(ws=ws,w=4+halo,d=7+halo,radius=3);
}

module coUsbC(ws,halo=1) {
	hull()
		holes(width=5.7,size=3.5,height=ws*2.1);

	if(halo)
		halo(ws=ws,w=23,d=8,radius=3);
}

module coIec(ws) {
	roundedCube([27,19,ws*2.1],center=true,radius=2);
	holes(width=40.5,size=2.8,height=ws*2.1);
}

// 1.3" 128x64 oled
module coDisplay_128x64(ws) {
	knockout(ws=ws,rect=[35,25],r=2,halo=12);
	knockout(ws=ws,rect=[13,30],r=2,halo=12);
	holes(width=30.5,depth=28.5,size=3.2,height=ws+10);
}

// 2.42" oled
module coDisplay_242(ws) {
	knockout(ws=ws,rect=[63,40.3],r=2,halo=0);
	translate([0,9,ws/2])
		knockout(ws=ws,rect=[25,40],r=2,halo=0);
	translate([0,1,ws/2+0.6])
		holes(width=67,depth=39.5,size=2.3,height=ws);
}

// 1.54" 240x240 round-ish tft
module coDisplay_240x240(ws,halo=8) {
	hull() {
		cylinder(h=ws*2,d=37,center=true);
		translate([0,-36/2+1,0])
			roundedCube([14,8,ws*2],radius=2,center=true);
	}

	if(halo)
		translate([0,0,ws])
			cylinder(h=ws,d=37+halo,center=true);

	translate([0,-36/2+1,ws])
		roundedCube([24,23,ws],radius=2,center=true);

	translate([0,-36/2-3,0])
		holes(width=19,size=3.2,height=ws+0.1);
}

// 16x2 character lcd
module coDisplay_1602(ws) {
	knockout(ws=ws,rect=[72.5,25.5],r=3,halo=10);
	holes(width=75,depth=31,size=3.5,height=ws+10);
}

module coSlots(ws,dia,length,count,vertical=true) {
	for(i=[1:count])
		translate([-(count*dia*3)/2 + i*dia*3 - (dia*3)/2, 0, ws/2])
			hull()
				if(vertical)
					holes(depth=length,size=dia,height=ws+0.1,fn=4);
				else
					holes(width=length,size=dia,height=ws+0.1,fn=4);
}

/*
	1.3" oled + encoder board
	Print-in-place buttons only work when this is on the top/bottom.
*/
module coDisplayEncoder(ws,throughHole=false,withButtons=true) {
	w = 65;
	d = 35.59;
	encoderBaseHeight = 4.59;

	assert(ws >= 5.2,"ws must be >= 5.2 for the display-encoder cutout");

	translate([0,0,ws/2]) {
		// countersink the entire board
		translate([0,0,ws-2.5])
			difference() {
				roundedCube([w+1,d+1,ws],radius=3,center=true);

				holes(width=59,depth=29,size=4.8,height=ws+10);

				for(side=[-1,1])
					translate([-w/2+7/2+8,side*12,0])
						scale([1.5,1,1])
							rotate([0,0,45])
								cylinder(h=ws+0.1,d=9,center=true,$fn=4);
			}

		// display window
		translate([w/2-35.5/2-3.5,0])
			difference() {
				roundedCube([35.5,24.5,ws+0.001],radius=0.5,center=true);

				translate([0,-24.5/2,-ws/2+1.2/2])
					cube([100,8,1.2],center=true);
			}

		translate([-w/2+7/2+8,0,0]) {
			// encoder shaft
			cylinder(h=ws+0.1,d=8,center=true);

			// encoder base
			translate([0,0,ws/2-encoderBaseHeight/2])
				roundedCube([18,14,encoderBaseHeight],radius=0.5,center=true);

			// two buttons
			for(side=[-1,1])
				translate([0,side*12,0]) {
					size = 10;
					gap  = 1.4;

					difference() {
						scale([1.5,1,1])
							rotate([0,0,45])
								cylinder(h=ws+0.1,d1=size/1.25,d2=size,center=true,$fn=4);

						if(withButtons)
							scale([1.5,1,1])
								rotate([0,0,45])
									cylinder(h=ws+0.1,d1=size/1.25-gap,d2=size-gap,center=true,$fn=4);
					}
				}
		}

		if(throughHole)
			holes(width=59,depth=29,size=3.5,height=ws+10);
		else
			translate([0,0,0.6])
				holes(width=59,depth=29,size=2.8,height=ws);
	}
}

// generic rectangular knockout with optional halo and corner holes
module knockout(ws,rect=[10,10],r=0.8,halo=10,spin=0,holes=0,hsize=2.8) {
	translate([0,0,ws/2])
		rotate([0,0,spin]) {
			roundedCube([rect[0],rect[1],ws+0.1],radius=r,center=true);

			if(halo)
				halo(ws=ws,w=rect[0]+halo,d=rect[1]+halo,radius=3);

			if(holes)
				holes(width=rect[0]+holes,depth=rect[1]+holes,size=hsize,height=ws*2);
		}
}

/*
	halo - thins the wall around a cutout, e.g. so a toggle switch made
	for a <=3mm panel can click into a thicker wall
*/
module halo(ws,w=20,d=20,radius=3) {
	translate([0,0,1.6])
		roundedCube([w,d,ws],radius=radius,center=false);
}

module roundHalo(ws,d) {
	translate([0,0,1.6])
		cylinder(h=ws-1.59,d=d,center=true);
}

// ===============================================================
// box building modules
// ===============================================================

module boxHalf(top=0) {
	height = (top) ? topHeight : baseHeight;

	difference() {
		roundedBox([width,depth,height],center=false,radius=ws+ichamfer+iradius,ws=ws,outside=false,
		           bottom=(top) ? topThickness : bottomThickness,chamfer=chamfer,ichamfer=ichamfer,chamfertop=false);

		if(angle)
			angleWedge(top=top);
	}
}

module angleWedge(top=0) {
	height = (top) ? topHeight : baseHeight;

	translate([0,depth/2+hingeDia/2+ws,height+0.01])
		rotate([90,0,-90])
			linear_extrude(width*2,center=true)
				polygon([ [0,0], [totalDepth,0], [totalDepth,-slope] ]);
}

module boxHinges(top=0) {
	height = (top) ? topHeight : baseHeight;

	for(i=[-(numHinges-1)/2:(numHinges-1)/2])
		// small gap so the lid sits flat
		translate([width/numHinges*i, depth/2+ws+hingeDia/2, height+0.2])
			rotate([0,(top) ? 180 : 0,0])
				hinge(1,hingeWidth,hingeDia,bore=hingeBore,top=(top) ? true : false,bottom=(top) ? false : true);
}

module hinge(num,width,dia,bore,top=true,bottom=true,gap=0.4) {
	thickness = (top) ? topHeight-chamfer : baseHeight-chamfer;

	// how far down the hinge base goes - never below the box height - chamfer
	z = (dia*1.5 > thickness) ? thickness : dia*1.5;

	if(hinges)
		difference() {
			for(x=[-num:num])
				if((x%2 == 0 && top) || (x%2 != 0 && bottom))
					translate([x*width,0,0])
						rotate([0,90,0])
							hull() {
								ccylinder(chamfer=0.5,h=width-gap,d=dia,center=true,$fn=15);

								translate([(x%2) ? z : -z, -dia/2-0.1, 0])
									cylinder(h=width-gap,d=0.001,center=true,$fn=30);
							}

			rotate([0,90,0])
				cylinder(h=hingeWidth*3+1,d=bore,center=true,$fn=60);
		}
}

// corner screw holes for a screw-down lid (not for angled tops)
module screwHoles(top) {
	h = (top) ? topHeight : baseHeight;
	thickness = (top) ? topThickness : bottomThickness;
	dia = supportBore * 3.5;
	maxSupportHeight = h - thickness;
	supportHeight = (taperedSupports) ? min(tan(45)*dia/2, maxSupportHeight) : maxSupportHeight;
	shift = ir - supportRadius;

	assert(ir+ws >= 3.2/2,"screwHoles need inside radius + ws >= 1.6");

	corners(shift=supportShift)
		translate([$x*shift, $y*shift, h-supportHeight])
			cylinder(h=(taperedSupports) ? supportHeight+0.001 : maxSupportHeight,
			         d=(top) ? 3.2 : 2.8, center=false);
}

// magnet holes for the lid closers
module magHoles(top) {
	h = (top) ? topHeight : baseHeight;
	shift = ir - supportRadius;

	corners(shift=supportShift)
		translate([$x*shift, $y*shift, h-(3.2 + ((top) ? lipHeight : 0) + slope)])
			rotate([angle/2,0,0])
				cylinder(h=h,d=magDia);
}

// full height corner supports
module supports(top) {
	thickness = (top) ? topThickness : bottomThickness;
	h = (top) ? topHeight : baseHeight;
	shift = ir - supportRadius;
	dia = supportDia;

	difference() {
		corners() {
			translate([$x*shift, $y*shift, 0])
				cylinder(h=h,d=dia,center=false);

			intersection() {
				translate([$x*(dia/3+shift), $y*(dia/3+shift), h/2+thickness])
					cube([dia,dia,h],center=true);

				cylinder(h=h,r=or);
			}
		}

		if(angle)
			angleWedge(top=top);
	}
}

/*
	place children at each corner that gets a support.
	With hinges only the front two corners are used.
	Sets $x, $y (-1 or 1) for the corner.
*/
module corners(shift=0,outside=false) {
	w = (outside) ? width : width + ws*2;
	d = (outside) ? depth : depth + ws*2;

	for(x=[-1,1], y=(hinges) ? [-1] : [-1,1])
		translate([x*(w/2-or-shift), y*(d/2-or-shift), 0]) {
			$x = x;
			$y = y;
			$shift = shift;
			children();
		}
}

// one tapered corner support
module tCorner(h) {
	dia = supportDia;
	shift = ir - supportRadius;

	hull() {
		translate([0,0,-supportCollar])
			hull() {
				translate([$x*shift, $y*shift, 0])
					cylinder(h=supportCollar,d=dia);

				// fill the small gap left by the radius difference
				intersection() {
					translate([$x*dia/2, $y*dia/2, supportCollar/2])
						cube([dia,dia,supportCollar],center=true);

					cylinder(h=supportCollar,r=or);
				}
			}

		if((h-supportCollar) >= dia)
			translate([cos(45)*ir*$x, sin(45)*ir*$y, -h])
				cylinder(h=0.001,r=0.001);
		else
			translate([0,0,-h])
				cylinder(h=0.001,d=dia-(h-supportCollar));
	}
}

module taperedSupports(top) {
	h = (top) ? topHeight : baseHeight;
	thickness = (top) ? topThickness : bottomThickness;
	dia = supportBore + supportWS;
	supportHeight = min(tan(60)*(dia+supportCollar), h-thickness);

	translate([0,0,h])
		difference() {
			corners()
				tCorner(h=supportHeight);

			if(angle)
				translate([0,0,-h])
					angleWedge(top=top);
		}
}
