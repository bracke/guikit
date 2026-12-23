--  This host passes a file to open as a command-line argument.
package body Glfw.Open_Requests.Host is
   function Install return Boolean is (False);

   function Send (Paths : Path_Vectors.Vector) return Boolean is
      pragma Unreferenced (Paths);
   begin
      return False;
   end Send;
end Glfw.Open_Requests.Host;
