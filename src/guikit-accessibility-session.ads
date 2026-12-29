with System;

with A11y.Hosts;

with Guikit.Draw;

package Guikit.Accessibility.Session is
   --  The application's one screen-reader session, through A11y.Hosts: every
   --  open window's frame nodes, published as one application tree, the host
   --  answered from the event loop, the active window reported, and the screen
   --  reader's requests handed back to the window they are for.
   --
   --  An application calls Start before its first window and Stop when it
   --  ends; for each window Attach_Window once it exists, Publish with each
   --  frame it draws (the nodes as shown: mirrored first in a right-to-left
   --  layout) and Forget when it closes; and on every pass of its event loop
   --  Service, Set_Active with the focused window, and Next_Request until it
   --  answers False, carrying out each request in its window as the click on
   --  the node's centre (Guikit.Accessibility.Centre_X/_Y) would be.
   --
   --  While no assistive technology listens, a window's changed nodes are
   --  published at most once per Guikit.Accessibility.Quiet_Publish_Interval
   --  (each window by its own interval); once one listens, every change at
   --  once. Unchanged nodes build no tree.
   --
   --  All of it runs on the application's event-loop task.

   --  Begin the session. Idempotent; the host registration waits for the
   --  first published tree.
   procedure Start;

   --  End the session: every window is forgotten, and a window that still
   --  draws, activates or closes after it registers nothing again (until
   --  Start). Idempotent.
   procedure Stop;

   --  Answer the screen reader through Window's native window (an HWND, an
   --  NSWindow: Glfw.Windows.Native.Handle), where the host looks there. A
   --  no-op on hosts that need no window.
   --
   --  @param Window The window.
   --  @param Native Its native handle.
   procedure Attach_Window (Window : Window_Id; Native : System.Address);

   --  Publish a window's frame nodes as its part of the application's tree,
   --  now or, while nobody listens, once its quiet interval has passed.
   --
   --  @param Window The window the frame was drawn for.
   --  @param Nodes The frame's accessibility nodes, as shown.
   procedure Publish (Window : Window_Id; Nodes : Guikit.Draw.Accessibility_Node_Vectors.Vector);

   --  The same, each node with its detail (node N takes Details (N)).
   --
   --  @param Window The window the frame was drawn for.
   --  @param Nodes The frame's accessibility nodes, as shown.
   --  @param Details What a screen reader reads of them beyond their names.
   procedure Publish
     (Window  : Window_Id;
      Nodes   : Guikit.Draw.Accessibility_Node_Vectors.Vector;
      Details : Guikit.Draw.Accessibility_Detail_Vectors.Vector);

   --  Have the screen reader speak Message (UTF-8): something that changed
   --  without moving the focus, as a turned page or a finished search.
   --  Assertive interrupts what it is saying. Nothing happens while stopped.
   --
   --  @param Message What to speak.
   --  @param Assertive Whether it interrupts.
   procedure Announce (Message : String; Assertive : Boolean := False);

   --  Take a closed window out of the tree; the last one closing unregisters
   --  the application until a window publishes again.
   --
   --  @param Window The window that closed.
   procedure Forget (Window : Window_Id);

   --  Answer the screen reader's pending queries, and publish what waited
   --  for its quiet interval (or for a listener that has just arrived).
   --  Call it on every pass of the event loop.
   procedure Service;

   --  Report which window has the keyboard focus; only a change reaches the
   --  screen reader, as a window (de)activation.
   --
   --  @param Window The focused window, or No_Window.
   procedure Set_Active (Window : Window_Id);

   --  The oldest thing the screen reader asked: Item.Node is the node's
   --  index in Window's last published nodes, Item.Bounds its rectangle as
   --  shown there. Requests for nodes no window holds any more are dropped.
   --
   --  @param Window The window the request is for.
   --  @param Item The request.
   --  @return False when none is waiting.
   function Next_Request (Window : out Window_Id; Item : out A11y.Hosts.Request) return Boolean;

   --  The oldest request of a screen reader for a node's text (move the
   --  caret, select a run), with its window and its node's index in that
   --  window's nodes. A request for a node no window holds is dropped.
   --
   --  @param Window The window the request is for.
   --  @param Item The request.
   --  @return False when none is waiting.
   function Next_Text_Request (Window : out Window_Id; Item : out A11y.Hosts.Text_Request) return Boolean;

   --  How many windows the application's tree holds.
   --
   --  @return The windows published and not forgotten since Start.
   function Published_Windows return Natural;

   --  How many windows have changed nodes waiting for their quiet interval.
   --
   --  @return The number of windows whose newest nodes are not published.
   function Waiting_Windows return Natural;

   --  The window the screen reader is told is active (Set_Active).
   --
   --  @return It, or No_Window.
   function Active_Window return Window_Id;

   --  How many trees have gone to the host since the program started; it
   --  wraps. A test compares it before and after a step to tell a published
   --  tree from one held back or dropped.
   --
   --  @return The wrapping count of trees handed to A11y.Hosts.
   function Host_Publishes return Natural;

   --  Publish as though no assistive technology listened, whatever the host
   --  says: for a test of the quiet interval on a host where a client may
   --  listen (any UI Automation client on Windows).
   --
   --  @param Ignore True to ignore listeners until called again with False.
   procedure Ignore_Listeners (Ignore : Boolean);

   --  Move every window's last publication time by By (negative: into the
   --  past), so a test checks the quiet interval without waiting it out.
   --
   --  @param By How far to move the times.
   procedure Shift_Publish_Times (By : Duration);

end Guikit.Accessibility.Session;
