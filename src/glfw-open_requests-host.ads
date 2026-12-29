private package Glfw.Open_Requests.Host is
   --  The host's side of Glfw.Open_Requests: one body per window system.

   --  Put the host's open-request handler in place, once.
   --
   --  @return Whether this host has one and it is installed.
   function Install return Boolean;

   --  Hand Paths to the installed handler as the host does.
   --
   --  @param Paths The files to ask for.
   --  @return Whether a handler was there to receive them.
   function Send (Paths : Path_Vectors.Vector) return Boolean;

end Glfw.Open_Requests.Host;
