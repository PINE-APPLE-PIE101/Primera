/// Small hull: any berth or seam; lands where the hull can_land.
#define OVERMAP_SHIP_SMALL "small"
/// Medium hull: any berth or seam; lands where the hull can_land.
#define OVERMAP_SHIP_MEDIUM "medium"
/// Capital hull: seam destinations only, never landing or a physical berth.
#define OVERMAP_SHIP_CAPITAL "capital"
/// Speed tolerance for arrival and docking.
#define OVERMAP_NAV_STOPPED_SPEED 0.05
/// Long world ticks are replayed in the same intervals as normal fast processing.
#define OVERMAP_MOTION_STEP (0.2 SECONDS)
/// A new pose is available on the shared flight parallax snapshot.
#define COMSIG_OVERMAP_PARALLAX_POSE "overmap_parallax_pose"
/// At nominal cadence a hull at the capture limit turns at most one tenth of a degree.
#define OVERMAP_DOCK_ANGULAR_SPEED 0.5

/// Mutually exclusive cruise and recovery phases.
#define OVERMAP_CRUISE_PREPARING 1
#define OVERMAP_CRUISE_ACTIVE 2
#define OVERMAP_CRUISE_BRAKING 3
#define OVERMAP_CRUISE_REBOOT 4
/// Successive availability stages of the ship's tactical systems.
#define OVERMAP_CRUISE_POWER 1
#define OVERMAP_CRUISE_RADAR 2
#define OVERMAP_CRUISE_SHIELDS 3
#define OVERMAP_CRUISE_WEAPONS 4
/// Acceleration gain from synchronized drives, applied only to available thrust.
#define OVERMAP_CRUISE_THRUST_GAIN 40
/// Electrical load of a synchronized drive at full demand, relative to ordinary thrust.
#define OVERMAP_CRUISE_POWER_GAIN 2

/** Registers the overmap module and its compile-time dependencies. */
/datum/modpack/overmap
	name = "Overmap"
	desc = "Космическая навигация, корабельные системы, межзвёздные рейсы и экспедиционные локации."
	author = "junkky"
