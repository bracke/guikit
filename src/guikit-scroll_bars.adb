package body Guikit.Scroll_Bars is

   procedure Place
     (Item     : in out Bar;
      X        : Natural;
      Y        : Natural;
      Width    : Natural;
      Length   : Natural;
      Thumb    : Guikit.Layout.Scrollbar_Thumb;
      Page     : Natural;
      Furthest : Natural) is
   begin
      Item :=
        (Item with delta
           Shown => True, X => X, Y => Y, Width => Width, Length => Length, Thumb => Thumb, Page => Page,
           Furthest => Furthest);
   end Place;

   procedure Remove (Item : in out Bar) is
   begin
      Item := (others => <>);
   end Remove;

   procedure Press
     (Item     : in out Bar;
      X        : Integer;
      Y        : Integer;
      Position : in out Natural;
      Taken    : out Boolean) is
   begin
      Item.Held := False;
      Taken := Item.Shown
        and then X >= Item.X and then X - Item.X < Item.Width
        and then Y >= Item.Y and then Y - Item.Y < Item.Length;
      if not Taken then
         return;
      elsif Y - Item.Y < Item.Thumb.Offset then
         Position := Position - Natural'Min (Position, Item.Page);
      elsif Y - Item.Y - Item.Thumb.Offset >= Item.Thumb.Length then
         Position := (if Item.Furthest - Natural'Min (Item.Furthest, Position) > Item.Page
                      then Position + Item.Page else Item.Furthest);
      else
         Item.Held := True;
         Item.Grip := Y - Item.Y - Item.Thumb.Offset;
         Item.Travel := Item.Length - Natural'Min (Item.Length, Item.Thumb.Length);
         Item.Most := Item.Furthest;
      end if;
   end Press;

   procedure Drag (Item : Bar; Y : Integer; Position : in out Natural) is
      Top : constant Long_Long_Integer :=
        Long_Long_Integer (Y) - Long_Long_Integer (Item.Grip) - Long_Long_Integer (Item.Y);
   begin
      if Item.Held and then Item.Travel > 0 then
         --  To the nearest position.
         Position :=
           Natural
             ((Long_Long_Integer'Max (0, Long_Long_Integer'Min (Top, Long_Long_Integer (Item.Travel)))
               * Long_Long_Integer (Item.Most) + Long_Long_Integer (Item.Travel / 2))
              / Long_Long_Integer (Item.Travel));
      end if;
   end Drag;

end Guikit.Scroll_Bars;
