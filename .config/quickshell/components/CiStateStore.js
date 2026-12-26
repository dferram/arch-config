.pragma library

// Last seen state per repo slug. Lives outside the widget, which is rebuilt on every
// workspace switch, and is shared by every screen so a failure notifies only once.
var lastState = {};
