Shader "Custom/Line-INSTANCE-PLANE"
{
    Properties
    {
        _LineColor ("Line Color", Color) = (1.0, 0.6, 0.0, 1.0) // Neon Amber
        _LineThickness ("Line Thickness", Range(0.0, 0.1)) = 0.02
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            Cull Off
            CGPROGRAM
            #pragma target 5.0
            
            #pragma vertex vert
            #pragma fragment frag
    
            #pragma multi_compile_instancing
     
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
                float3 normal : NORMAL;   // Holds segment direction vector passed from mesh
                float2 uv     : TEXCOORD0; // x = side offset (-1 or 1)
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
            };

            float4 _LineColor;
            float _LineThickness;

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);

                float3 baselinePoint = v.vertex.xyz; // [cite: 15]
                float3 segmentDirRaw = v.normal;    // [cite: 16]

                // BYPASS DEFORMATION: Use the raw structural directions directly
                float3 dynamicSegmentDir = normalize(segmentDirRaw);

                // Compute the ribbon's side-expansion vector perpendicular to the static path
                float3 localPerpendicular = cross(dynamicSegmentDir, float3(0.0f, 1.0f, 0.0f));
                if (length(localPerpendicular) < 0.001f)
                {
                    localPerpendicular = cross(dynamicSegmentDir, float3(0.0f, 0.0f, 1.0f));
                }
                localPerpendicular = normalize(localPerpendicular);

                // Extrude outwards strictly based on the side index sign and thickness property
                float3 finalPosition = baselinePoint + localPerpendicular * v.uv.x * _LineThickness; // [cite: 22]
                o.vertex = UnityObjectToClipPos(float4(finalPosition, 1.0f)); // [cite: 23]
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                return _LineColor; // [cite: 24]
            }
            ENDCG
        }
    }
}