with Ada.Containers.Indefinite_Vectors;

package Glfw.Open_Requests is
   --  Files the desktop asks the app to open while it runs or as it starts. On
   --  macOS Finder sends them as an open-document event, for a file opened with
   --  the app, dropped on its Dock icon, or the one that launched it; GLFW does
   --  not pass that event on, so Install adds the handler to GLFW's application
   --  delegate and the paths wait here. Elsewhere a file to open is a
   --  command-line argument and nothing arrives here.

   --  Ordered paths in the sequence supplied by the host.
   package Path_Vectors is new Ada.Containers.Indefinite_Vectors (Positive, String);

   --  Requests past this many, not yet taken, are dropped.
   Max_Pending : constant := 256;

   --  Receive the host's open requests from now on. Call it before Glfw.Init,
   --  which is when macOS delivers the files an app is launched with.
   --
   --  @return True when the host sends requests this way and the handler is
   --    in place; False elsewhere, or when GLFW's delegate already has one.
   function Install return Boolean;

   --  The paths asked for since the last Take, oldest first, at most Limit;
   --  any more stay for the next Take.
   --
   --  @param Limit The most paths to return.
   --  @return The paths.
   function Take (Limit : Positive := Max_Pending) return Path_Vectors.Vector;

   --  Queue Path as the host handler does, after any already pending; past
   --  Max_Pending it is dropped. An empty path is ignored.
   --
   --  @param Path The file to open, as the host names it.
   procedure Add (Path : String);

   --  For tests: hand Paths to the installed handler the way the host does,
   --  on macOS as file URLs in an application:openURLs: message sent to a
   --  GLFW application delegate. False where Install has no handler to send
   --  to.
   --
   --  @param Paths The files to ask for.
   --  @return Whether the message was sent.
   function Send_Through_Host (Paths : Path_Vectors.Vector) return Boolean;

end Glfw.Open_Requests;
