with Glfw.Open_Requests.Host;

package body Glfw.Open_Requests is

   protected Queue is
      procedure Push (Path : String);
      procedure Pop (Limit : Positive; Into : out Path_Vectors.Vector);
   private
      Pending : Path_Vectors.Vector;
   end Queue;

   protected body Queue is
      procedure Push (Path : String) is
      begin
         if Natural (Pending.Length) < Max_Pending then
            Pending.Append (Path);
         end if;
      end Push;

      procedure Pop (Limit : Positive; Into : out Path_Vectors.Vector) is
      begin
         Into := Path_Vectors.Empty_Vector;
         while not Pending.Is_Empty and then Natural (Into.Length) < Limit loop
            Into.Append (Pending.First_Element);
            Pending.Delete_First;
         end loop;
      end Pop;
   end Queue;

   function Install return Boolean is (Host.Install);

   function Take (Limit : Positive := Max_Pending) return Path_Vectors.Vector is
      Result : Path_Vectors.Vector;
   begin
      Queue.Pop (Limit, Result);
      return Result;
   end Take;

   procedure Add (Path : String) is
   begin
      if Path'Length > 0 then
         Queue.Push (Path);
      end if;
   end Add;

   function Send_Through_Host (Paths : Path_Vectors.Vector) return Boolean is (Host.Send (Paths));

end Glfw.Open_Requests;
