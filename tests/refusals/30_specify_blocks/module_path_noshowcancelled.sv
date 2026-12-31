module Child(input a, output b);
  assign b = a;
  specify
    noshowcancelled b;
    (a => b) = 3;
  endspecify
endmodule

module Top;
  reg a;
  wire b;
  Child child (a, b);
endmodule
