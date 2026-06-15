using UnityEngine;

[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class ProceduralCubeMetasegment_17 : MonoBehaviour
{
    [Header("Shader & Material")]
    public Shader metaballShader;
    public Material metaballMaterial;

    [Header("Grid Layout")]
    public int gridWidth = 10;
    public int gridLength = 10;
    public float spacing = 4.5f;

    [Header("Visual Configurations")]
    [ColorUsage(true, true)] public Color metaballColor = new Color(1.0f, 0.6f, 0.0f, 1.0f); 
    [Range(0.01f, 0.5f)] public float baseLineRadius = 0.5f;   // 0.5 makes the cylinder diameter exactly match the box thickness
    [Range(0.5f, 15.0f)] public float segmentLength = 4.0f;     // Physical box length scale

    [Header("Wireframe Settings")]
    [ColorUsage(true, true)] public Color wireframeColor = new Color(1.0f, 1.0f, 1.0f, 0.3f); 
    [Range(0.001f, 0.02f)] public float wireframeThickness = 0.003f;

    private Mesh combinedMetacubeMesh;
    private Matrix4x4[] instancedMatrices;
    private RenderParams renderParams;
    private MaterialPropertyBlock propertyBlock;

    private Vector4[] colorArray;
    private float[] radiusArray;
    private Vector4[] wireColorArray;
    private float[] wireThicknessArray;

    void Start()
    {
        if (metaballMaterial == null && metaballShader != null)
        {
            metaballMaterial = new Material(metaballShader);
        }
        else if (metaballMaterial == null)
        {
            metaballShader = Shader.Find("Custom/ProceduralCubeMetasegment5");
            if (metaballShader != null)
                metaballMaterial = new Material(metaballShader);
        }

        BuildCombinedMetacubeMesh();
        ConfigureRenderParameters();
    }

    void Update()
    {
        BuildInstanceMatrices();
        
        if (instancedMatrices == null || instancedMatrices.Length == 0 || metaballMaterial == null) 
            return;

        UpdateMaterialProperties();
        Graphics.RenderMeshInstanced(renderParams, combinedMetacubeMesh, 0, instancedMatrices);
    }

    void BuildCombinedMetacubeMesh()
    {
        // Keep the proxy bounding box mesh entirely locked as a pristine, un-skewed uniform cube
        float size = 0.5f; 

        Vector3[] vertices = new Vector3[24];
        int[] indices = new int[36];

        // Front Face
        vertices[0] = new Vector3(-size, -size,  size); vertices[1] = new Vector3( size, -size,  size);
        vertices[2] = new Vector3( size,  size,  size); vertices[3] = new Vector3(-size,  size,  size);
        // Back Face
        vertices[4] = new Vector3( size, -size, -size); vertices[5] = new Vector3(-size, -size, -size);
        vertices[6] = new Vector3(-size,  size, -size); vertices[7] = new Vector3( size,  size, -size);
        // Left Face
        vertices[8] = new Vector3(-size, -size, -size); vertices[9] = new Vector3(-size, -size,  size);
        vertices[10] = new Vector3(-size,  size,  size); vertices[11] = new Vector3(-size,  size, -size);
        // Right Face
        vertices[12] = new Vector3( size, -size,  size); vertices[13] = new Vector3( size, -size, -size);
        vertices[14] = new Vector3( size,  size, -size); vertices[15] = new Vector3( size,  size,  size);
        // Top Face
        vertices[16] = new Vector3(-size,  size,  size); vertices[17] = new Vector3( size,  size,  size);
        vertices[18] = new Vector3( size,  size, -size); vertices[19] = new Vector3(-size,  size, -size);
        // Bottom Face
        vertices[20] = new Vector3(-size, -size, -size); vertices[21] = new Vector3( size, -size, -size);
        vertices[22] = new Vector3( size, -size,  size); vertices[23] = new Vector3(-size, -size,  size);

        int triIdx = 0;
        for (int i = 0; i < 24; i += 4)
        {
            indices[triIdx + 0] = i + 0; indices[triIdx + 1] = i + 2; indices[triIdx + 2] = i + 1;
            indices[triIdx + 3] = i + 0; indices[triIdx + 4] = i + 3; indices[triIdx + 5] = i + 2;
            triIdx += 6;
        }

        combinedMetacubeMesh = new Mesh();
        combinedMetacubeMesh.vertices = vertices;
        combinedMetacubeMesh.triangles = indices;
        combinedMetacubeMesh.RecalculateBounds();
    }

    void BuildInstanceMatrices()
    {
        int count = gridWidth * gridLength;
        if (count > 1023) count = 1023; 

        if (instancedMatrices == null || instancedMatrices.Length != count)
        {
            instancedMatrices = new Matrix4x4[count];
            colorArray = new Vector4[count];
            radiusArray = new float[count];
            wireColorArray = new Vector4[count];
            wireThicknessArray = new float[count];
        }

        // Compute true bounding box depth and height directly from the absolute scale diameter (Radius * 2)
        float boxThickness = baseLineRadius * 2f;
        
        // Pass the explicit dimensions via the transform scale cleanly. 
        Vector3 instanceScale = new Vector3(segmentLength, boxThickness, boxThickness);

        int index = 0;
        for (int z = 0; z < gridLength; z++)
        {
            for (int x = 0; x < gridWidth; x++)
            {
                if (index >= count) break;
                
                Vector3 position = new Vector3(x * spacing, 0f, z * spacing) + transform.position;
                instancedMatrices[index] = Matrix4x4.TRS(position, Quaternion.identity, instanceScale);
                index++;
            }
        }
    }

    void ConfigureRenderParameters()
    {
        float totalWidth = gridWidth * spacing;
        float totalLength = gridLength * spacing;
        
        Bounds cullingBounds = new Bounds(
            transform.position + new Vector3(totalWidth * 0.5f, 0, totalLength * 0.5f), 
            new Vector3(totalWidth + 150f, 150f, totalLength + 150f)
        );

        propertyBlock = new MaterialPropertyBlock();

        renderParams = new RenderParams(metaballMaterial)
        {
            receiveShadows = false,
            shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off,
            worldBounds = cullingBounds,
            matProps = propertyBlock
        };
    }

    void UpdateMaterialProperties()
    {
        int count = instancedMatrices.Length;

        for (int i = 0; i < count; i++)
        {
            colorArray[i] = metaballColor;
            
            // Lock the local shader's parameter to 0.5. Since the transform scale matches the 
            // physical bounding limits perfectly, the cylinder will stay perfectly edge-to-edge.
            radiusArray[i] = 0.5f; 
            
            wireColorArray[i] = wireframeColor;
            wireThicknessArray[i] = wireframeThickness;
        }

        propertyBlock.SetVectorArray("_Color", colorArray);
        propertyBlock.SetFloatArray("_LineRadius", radiusArray);
        propertyBlock.SetVectorArray("_WireColor", wireColorArray);
        propertyBlock.SetFloatArray("_WireThickness", wireThicknessArray);
    }
}