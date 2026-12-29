with Ada.Containers.Vectors;

with A11y.Geometry;
with A11y.Hosts;
with A11y.Roles;
with A11y.States;

with Guikit.Draw;

package Guikit.Accessibility is
   --  Screen-reader support for a guikit application: what a frame shows, as the
   --  accessibility nodes its widgets and the application appended while drawing
   --  it (Guikit.Draw.Accessibility_Node), made into the tree a screen reader
   --  reads, in the a11y crate's A11y vocabulary.
   --
   --  The rules here are pure -- roles, states, nesting by geometry, combining
   --  the trees of several windows and routing a request back to its window --
   --  so they can be tested without a host service. Guikit.Accessibility.Session
   --  holds the application's one screen-reader session: it publishes each
   --  window's nodes, keeps the host answered and hands back what the screen
   --  reader asked for.
   --
   --  What a node means stays the application's: it appends the nodes (a widget
   --  appends its own), names them in its own catalogue's words, and carries out
   --  a request as it would the click it stands for.

   --  An application's window, as the session knows it: any number the
   --  application keeps unique among its open windows. No_Window is none.
   type Window_Id is new Natural;

   --  Sentinel for an absent window or an unresolved node.
   No_Window : constant Window_Id := 0;

   --  The A11y role a frame node is published as.
   --
   --  @param Role The node's role.
   --  @return Its A11y role.
   function Role_Of (Role : Guikit.Draw.Accessibility_Role) return A11y.Roles.Role;

   --  The A11y states a frame node is published with: enabled, visible and
   --  showing as drawn; focusable and selectable by role; Selected as the
   --  role means it (selected item, pressed button, checked box).
   --
   --  @param Node The frame node.
   --  @return Its state set.
   function States_Of (Node : Guikit.Draw.Accessibility_Node) return A11y.States.State_Set;

   --  A frame node's rectangle, in framebuffer pixels.
   --
   --  @param Node The frame node.
   --  @return Its rectangle.
   function Bounds_Of (Node : Guikit.Draw.Accessibility_Node) return A11y.Geometry.Rectangle;

   --  A frame's nodes as a tree: each node keeps its place (the tree's node
   --  N is Nodes (N)), nested in the tightest node whose rectangle encloses
   --  it; the first focused node is the tree's focus. A text input or area,
   --  static text, status, heading or progress bar holds no nodes: one drawn
   --  over it (a dialog over a text area) nests in its container instead.
   --
   --  @param Nodes The frame's nodes, in reading order.
   --  @return The tree, empty for no nodes.
   function Tree_Of (Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector) return A11y.Hosts.Tree;

   --  The same tree, each node with its detail: node N takes Details (N),
   --  and a node past the details' end has none.
   --
   --  @param Nodes The frame's nodes, in reading order.
   --  @param Details Their details.
   --  @return The tree.
   function Tree_Of
     (Nodes   : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Details : Guikit.Draw.Accessibility_Detail_Vectors.Vector)
      return A11y.Hosts.Tree;

   --  One window's tree, for Combine.
   --
   --  @field Window Identifier used to route requests.
   --  @field Tree Accessibility hierarchy of this window.
   type Window_Tree is record
      Window : Window_Id := No_Window;
      Tree   : A11y.Hosts.Tree;
   end record;

   --  Per-window trees in application reading order.
   package Window_Tree_Vectors is new Ada.Containers.Vectors (Positive, Window_Tree);

   --  Where one window's nodes stand in a combined tree: after Offset nodes,
   --  Count of them.
   --
   --  @field Window Owner of this range.
   --  @field Offset Number of nodes preceding this window.
   --  @field Count Number of nodes contributed by this window.
   type Window_Span is record
      Window : Window_Id := No_Window;
      Offset : Natural := 0;
      Count  : Natural := 0;
   end record;

   --  Ranges for routing combined node indices back to individual windows.
   package Window_Span_Vectors is new Ada.Containers.Vectors (Positive, Window_Span);

   --  The application's tree: every window's tree side by side, in the
   --  order given. The active window's root is marked Active and its focus
   --  is the tree's focus; no other window's focus is.
   --
   --  @param Windows Each open window's tree.
   --  @param Active The window with the keyboard focus, or No_Window.
   --  @param Combined The application's tree.
   --  @param Spans Where each window's nodes stand in it, in the same order.
   procedure Combine
     (Windows  : Window_Tree_Vectors.Vector;
      Active   : Window_Id;
      Combined : out A11y.Hosts.Tree;
      Spans    : out Window_Span_Vectors.Vector);

   --  The window a node of a combined tree belongs to, and the node's index
   --  in that window's own tree -- the same as in the frame nodes it was
   --  built from (Tree_Of).
   --
   --  @param Spans Where each window's nodes stand (Combine).
   --  @param Node The node's index in the combined tree.
   --  @param Window Its window, No_Window when none holds it.
   --  @param Local Its index in that window's tree, 0 when none.
   procedure Locate
     (Spans  : Window_Span_Vectors.Vector;
      Node   : Natural;
      Window : out Window_Id;
      Local  : out Natural);

   --  How often, at most, a window's changed tree is published while no
   --  assistive technology listens: often enough that one starting up finds
   --  a tree, rarely enough that a pointer moving over a window costs no
   --  tree builds.
   Quiet_Publish_Interval : constant Duration := 1.0;

   --  Whether a changed tree is published now: always a window's first (it
   --  registers the application), every one while an assistive technology
   --  listens, and otherwise once the quiet interval has passed.
   --
   --  @param First True for the window's first tree.
   --  @param Listening True when an assistive technology listens.
   --  @param Quiet_Passed True once Quiet_Publish_Interval has passed since
   --    the window's last publication (or there was none).
   --  @return True to publish now; False to let it wait.
   function Publish_Due (First, Listening, Quiet_Passed : Boolean) return Boolean is
     (First or else Listening or else Quiet_Passed);

   --  The point a request acts at, as a click would: its node's centre, in
   --  the framebuffer pixels the node was published in.
   --
   --  @param Item The request.
   --  @return The centre's X.
   function Centre_X (Item : A11y.Hosts.Request) return Natural;

   --  Locate the vertical midpoint of the node for pointer activation.
   --
   --  @param Item The request.
   --  @return The centre's Y (see Centre_X).
   function Centre_Y (Item : A11y.Hosts.Request) return Natural;

   --  A rectangle in framebuffer pixels, as a frame node holds one.
   --
   --  @field X Left edge in pixels.
   --  @field Y Top edge in pixels.
   --  @field Width Width in pixels.
   --  @field Height Height in pixels.
   type Pixel_Box is record
      X      : Natural := 0;
      Y      : Natural := 0;
      Width  : Natural := 0;
      Height : Natural := 0;
   end record;

   --  A request's node rectangle, in framebuffer pixels.
   --
   --  @param Item The request.
   --  @return The rectangle, clipped to non-negative pixels.
   function Box_Of (Item : A11y.Hosts.Request) return Pixel_Box;

end Guikit.Accessibility;
